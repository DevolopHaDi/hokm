import 'package:flutter_test/flutter_test.dart';
import 'package:hokm/engine/ai.dart';
import 'package:hokm/engine/cards.dart';
import 'package:hokm/engine/engine.dart';
import 'package:hokm/engine/game_state.dart';

PlayingCard c(String s) {
  final suit = {'S': Suit.spades, 'H': Suit.hearts, 'D': Suit.diamonds, 'C': Suit.clubs}[s[s.length - 1]]!;
  final r = s.substring(0, s.length - 1);
  final rank = {'A': 14, 'K': 13, 'Q': 12, 'J': 11}[r] ?? int.parse(r);
  return PlayingCard(suit, rank);
}

GameState playingState({required List<List<String>> hands, Suit trump = Suit.hearts, int hakem = 0}) {
  final s = GameState.initial();
  s.hakem = hakem;
  s.trump = trump;
  s.hands = [for (final h in hands) h.map(c).toList()];
  s.phase = Phase.playing;
  s.turn = hakem;
  s.leader = hakem;
  return s;
}

void main() {
  group('cards', () {
    test('ids round-trip', () {
      for (var i = 0; i < 52; i++) {
        expect(PlayingCard.fromId(i).id, i);
      }
      expect(PlayingCard.fullDeck().toSet().length, 52);
    });
    test('rng is deterministic', () {
      final a = PlayingCard.fullDeck(), b = PlayingCard.fullDeck();
      Rng(42).shuffle(a);
      Rng(42).shuffle(b);
      expect(a, b);
    });
  });

  group('hakem selection', () {
    test('first ace owner becomes hakem (counter-clockwise from seat 0)', () {
      expect(HokmEngine.hakemFromDraw([c('2S'), c('KH'), c('AD')]), 2);
      expect(HokmEngine.hakemFromDraw([c('AC')]), 0);
      expect(HokmEngine.hakemFromDraw([c('2S'), c('3S'), c('4S'), c('5S'), c('AS')]), 0);
      expect(HokmEngine.hakemFromDraw([c('2S'), c('3S'), c('4S'), c('AH')]), 3);
    });
    test('newGame draw ends on first ace', () {
      for (var seed = 1; seed < 40; seed++) {
        final s = HokmEngine.newGame(seed: seed);
        expect(s.hakemDraw.last.card.isAce, isTrue);
        expect(s.hakemDraw.where((t) => t.card.isAce).length, 1);
        expect(s.hakem, s.hakemDraw.last.seat);
        for (var i = 0; i < s.hakemDraw.length; i++) {
          expect(s.hakemDraw[i].seat, i % 4);
        }
      }
    });
  });

  group('dealing', () {
    test('5 cards then 4+4 to everyone, 52 unique', () {
      var s = HokmEngine.dealFirstFive(HokmEngine.newGame(seed: 7));
      expect(s.phase, Phase.choosingTrump);
      for (final h in s.hands) {
        expect(h.length, 5);
      }
      expect(s.stock.length, 32);
      s = HokmEngine.chooseTrump(s, Suit.spades);
      expect(s.phase, Phase.playing);
      final all = <int>{};
      for (final h in s.hands) {
        expect(h.length, 13);
        all.addAll(h.map((e) => e.id));
      }
      expect(all.length, 52);
      expect(s.turn, s.hakem, reason: 'hakem leads first trick');
      expect(s.dealOrder.length, 52);
    });
  });

  group('legal moves', () {
    test('must follow suit when possible', () {
      final s = playingState(hands: [
        ['AS', '2H', '3D'],
        ['KS', '5H', '6C'],
        ['QS', '7H', '8C'],
        ['JS', '9H', '10C'],
      ]);
      var t = HokmEngine.play(s, 0, c('3D'));
      // seat 1 has no diamonds → anything
      expect(HokmEngine.legalMoves(t, 1).length, 3);
      t = HokmEngine.play(t, 1, c('5H'));
      expect(t.voids[1].contains(Suit.diamonds), isTrue);
      final s2 = HokmEngine.play(s, 0, c('AS'));
      expect(HokmEngine.legalMoves(s2, 1), [c('KS')]);
      expect(() => HokmEngine.play(s2, 1, c('5H')), throwsA(isA<IllegalMove>()));
      expect(() => HokmEngine.play(s2, 2, c('QS')), throwsA(isA<IllegalMove>()), reason: 'not his turn');
    });
  });

  group('trick winner', () {
    test('highest of lead suit wins without trump', () {
      final plays = [TrickPlay(0, c('10S')), TrickPlay(1, c('KS')), TrickPlay(2, c('AD')), TrickPlay(3, c('2S'))];
      expect(HokmEngine.trickWinnerSeat(plays, Suit.hearts), 1);
    });
    test('any trump beats lead suit; highest trump wins', () {
      final plays = [TrickPlay(0, c('AS')), TrickPlay(1, c('2H')), TrickPlay(2, c('KS')), TrickPlay(3, c('5H'))];
      expect(HokmEngine.trickWinnerSeat(plays, Suit.hearts), 3);
    });
    test('off-suit non-trump never wins', () {
      final plays = [TrickPlay(2, c('3C')), TrickPlay(3, c('AD')), TrickPlay(0, c('AS')), TrickPlay(1, c('4C'))];
      expect(HokmEngine.trickWinnerSeat(plays, Suit.hearts), 1);
    });
    test('winner leads next trick', () {
      var s = playingState(hands: [
        ['2S', '3S'],
        ['AS', '4S'],
        ['5S', '6S'],
        ['7S', '8S'],
      ]);
      s = HokmEngine.play(s, 0, c('2S'));
      s = HokmEngine.play(s, 1, c('AS'));
      s = HokmEngine.play(s, 2, c('5S'));
      s = HokmEngine.play(s, 3, c('7S'));
      expect(s.phase, Phase.trickComplete);
      s = HokmEngine.collectTrick(s);
      expect(s.turn, 1);
      expect(s.tricksWon, [0, 1]);
      expect(s.lastTrickWinner, 1);
    });
  });

  group('scoring', () {
    test('normal win = 1, kot = 2, hakem-kot = 3', () {
      expect(HokmEngine.scoreFor(winnerTeam: 0, hakemTeam: 0, loserTricks: 3), 1);
      expect(HokmEngine.scoreFor(winnerTeam: 1, hakemTeam: 0, loserTricks: 6), 1);
      expect(HokmEngine.scoreFor(winnerTeam: 0, hakemTeam: 0, loserTricks: 0), 2);
      expect(HokmEngine.scoreFor(winnerTeam: 1, hakemTeam: 0, loserTricks: 0), 3);
    });

    test('round ends when a team reaches 7 tricks; kot detected', () {
      final s = GameState.initial(targetScore: 7);
      s.hakem = 1;
      s.trump = Suit.spades;
      s.phase = Phase.trickComplete;
      s.tricksWon = [6, 0];
      s.trick = [TrickPlay(0, c('AH')), TrickPlay(1, c('2H')), TrickPlay(2, c('3H')), TrickPlay(3, c('4H'))];
      final r = HokmEngine.collectTrick(s);
      expect(r.phase, Phase.roundOver);
      expect(r.lastResult!.winnerTeam, 0);
      expect(r.lastResult!.kot, isTrue);
      expect(r.lastResult!.hakemKot, isTrue);
      expect(r.scores, [3, 0]);
    });

    test('match ends at target score', () {
      final s = GameState.initial(targetScore: 3);
      s.hakem = 0;
      s.scores = [2, 1];
      s.trump = Suit.spades;
      s.phase = Phase.trickComplete;
      s.tricksWon = [6, 4];
      s.trick = [TrickPlay(0, c('AH')), TrickPlay(1, c('2H')), TrickPlay(2, c('3H')), TrickPlay(3, c('4H'))];
      final r = HokmEngine.collectTrick(s);
      expect(r.phase, Phase.gameOver);
      expect(r.matchWinner, 0);
    });
  });

  group('hakem rotation', () {
    test('hakem stays when his team wins, else passes to the right (next seat)', () {
      expect(HokmEngine.nextHakem(0, 0), 0);
      expect(HokmEngine.nextHakem(0, 1), 1);
      expect(HokmEngine.nextHakem(3, 0), 0);
      expect(HokmEngine.nextHakem(2, 0), 2);
    });
  });

  group('serialization', () {
    test('state json round-trip mid-game', () {
      var s = HokmEngine.chooseTrump(HokmEngine.dealFirstFive(HokmEngine.newGame(seed: 3)), Suit.clubs);
      s = HokmEngine.play(s, s.turn, HokmEngine.legalMoves(s, s.turn).first);
      final r = GameState.fromJson(s.toJson());
      expect(r.toJson(), s.toJson());
    });
  });

  group('full games with bots', () {
    for (final level in BotLevel.values) {
      test('bots ($level) finish legal matches', () {
        for (var seed = 1; seed <= 6; seed++) {
          var s = HokmEngine.newGame(seed: seed, targetScore: 7);
          s = HokmEngine.dealFirstFive(s);
          final bots = [for (var i = 0; i < 4; i++) HokmBot(level, seed: seed * 10 + i)];
          var guard = 0;
          while (s.phase != Phase.gameOver && guard++ < 10000) {
            switch (s.phase) {
              case Phase.choosingTrump:
                s = HokmEngine.chooseTrump(s, HokmBot.chooseTrump(s.hands[s.hakem]));
              case Phase.playing:
                s = HokmEngine.play(s, s.turn, bots[s.turn].chooseCard(s, s.turn));
              case Phase.trickComplete:
                s = HokmEngine.collectTrick(s);
              case Phase.roundOver:
                s = HokmEngine.nextRound(s);
              default:
                fail('unexpected phase ${s.phase}');
            }
          }
          expect(s.phase, Phase.gameOver);
          expect(s.scores.any((x) => x >= 7), isTrue);
        }
      });
    }

    test('pro team beats easy team more often than not', () {
      var proWins = 0;
      for (var seed = 1; seed <= 30; seed++) {
        var s = HokmEngine.dealFirstFive(HokmEngine.newGame(seed: seed, targetScore: 3));
        final bots = [
          HokmBot(BotLevel.pro, seed: seed),
          HokmBot(BotLevel.easy, seed: seed + 1),
          HokmBot(BotLevel.pro, seed: seed + 2),
          HokmBot(BotLevel.easy, seed: seed + 3),
        ];
        while (s.phase != Phase.gameOver) {
          switch (s.phase) {
            case Phase.choosingTrump:
              s = HokmEngine.chooseTrump(s, HokmBot.chooseTrump(s.hands[s.hakem]));
            case Phase.playing:
              s = HokmEngine.play(s, s.turn, bots[s.turn].chooseCard(s, s.turn));
            case Phase.trickComplete:
              s = HokmEngine.collectTrick(s);
            case Phase.roundOver:
              s = HokmEngine.nextRound(s);
            default:
              break;
          }
        }
        if (s.matchWinner == 0) proWins++;
      }
      expect(proWins, greaterThan(15));
    });
  });

  group('ai', () {
    test('trump choice prefers longest/strongest suit', () {
      expect(HokmBot.chooseTrump([c('2H'), c('5H'), c('9H'), c('AS'), c('KS')]), Suit.hearts);
      expect(HokmBot.chooseTrump([c('AS'), c('KS'), c('2H'), c('3H'), c('4C')]), Suit.spades);
    });
    test('pro does not overtake partner sure trick', () {
      // seat 0 leads AS (master), seat 1 plays 2S, seat 2 (partner) holds KS and 3S
      var s = playingState(hands: [
        ['AS', '4D'],
        ['2S', '5D'],
        ['KS', '3S'],
        ['9S', '6D'],
      ]);
      s = HokmEngine.play(s, 0, c('AS'));
      s = HokmEngine.play(s, 1, c('2S'));
      expect(HokmBot(BotLevel.pro).chooseCard(s, 2), c('3S'));
    });
    test('pro ruffs an opponent winner with the lowest trump when last', () {
      var s = playingState(
        hakem: 1,
        hands: [
          ['2H', '9H', 'KH', '3C'],
          ['AS', '4D'],
          ['5S', '5D'],
          ['6S', '6D'],
        ],
      );
      s.turn = 1;
      s = HokmEngine.play(s, 1, c('AS'));
      s = HokmEngine.play(s, 2, c('5S'));
      s = HokmEngine.play(s, 3, c('6S'));
      expect(HokmBot(BotLevel.pro).chooseCard(s, 0), c('2H'));
    });
  });
}
