// Pure rules engine for Hokm. Every operation returns a NEW GameState.
import 'cards.dart';
import 'game_state.dart';

class IllegalMove implements Exception {
  final String message;
  IllegalMove(this.message);
  @override
  String toString() => 'IllegalMove: $message';
}

class HokmEngine {
  static const tricksToWinRound = 7;

  /// Starts a match: draws cards face-up one by one (counter-clockwise starting
  /// from [firstSeat]) until the first ace appears; its owner becomes hakem.
  static GameState newGame({int targetScore = 7, int seed = 1, int firstSeat = 0}) {
    final s = GameState.initial(targetScore: targetScore, seed: seed);
    final rng = Rng(seed);
    final deck = PlayingCard.fullDeck();
    rng.shuffle(deck);
    var seat = firstSeat;
    for (final c in deck) {
      s.hakemDraw.add(TrickPlay(seat, c));
      if (c.isAce) {
        s.hakem = seat;
        break;
      }
      seat = nextSeat(seat);
    }
    s.rngState = rng.state;
    s.phase = Phase.selectingHakem;
    return s;
  }

  /// Hakem selection from a known draw sequence (used by tests / tutorials).
  static int hakemFromDraw(List<PlayingCard> draw, {int firstSeat = 0}) {
    var seat = firstSeat;
    for (final c in draw) {
      if (c.isAce) return seat;
      seat = nextSeat(seat);
    }
    throw ArgumentError('no ace in draw');
  }

  /// Shuffles and deals 5 cards to every player (starting with the hakem).
  static GameState dealFirstFive(GameState state, {List<PlayingCard>? presetDeck}) {
    final s = state.copy();
    assert(s.hakem >= 0);
    final rng = Rng(s.rngState);
    final deck = presetDeck != null ? List.of(presetDeck) : PlayingCard.fullDeck();
    if (presetDeck == null) rng.shuffle(deck);
    s.rngState = rng.state;
    s.hands = [[], [], [], []];
    s.dealOrder = [];
    s.trick = [];
    s.lastTrick = [];
    s.lastTrickWinner = -1;
    s.played = [];
    s.voids = [{}, {}, {}, {}];
    s.tricksWon = [0, 0];
    s.tricksBySeat = [0, 0, 0, 0];
    s.trump = null;
    s.trickNumber = 0;
    s.roundNumber += 1;
    var idx = 0;
    for (var p = 0; p < 4; p++) {
      final seat = (s.hakem + p) % 4;
      for (var k = 0; k < 5; k++) {
        final c = deck[idx++];
        s.hands[seat].add(c);
        s.dealOrder.add(c.id);
      }
    }
    s.stock = deck.sublist(idx);
    s.phase = Phase.choosingTrump;
    s.turn = s.hakem;
    s.leader = s.hakem;
    return s;
  }

  /// Hakem declares trump; remaining cards are dealt 4 + 4.
  static GameState chooseTrump(GameState state, Suit trump) {
    if (state.phase != Phase.choosingTrump) throw IllegalMove('not choosing trump');
    final s = state.copy();
    s.trump = trump;
    var idx = 0;
    for (var batch = 0; batch < 2; batch++) {
      for (var p = 0; p < 4; p++) {
        final seat = (s.hakem + p) % 4;
        for (var k = 0; k < 4; k++) {
          final c = s.stock[idx++];
          s.hands[seat].add(c);
          s.dealOrder.add(c.id);
        }
      }
    }
    s.stock = [];
    s.phase = Phase.playing;
    s.leader = s.hakem;
    s.turn = s.hakem;
    return s;
  }

  /// Cards [seat] may legally play right now.
  static List<PlayingCard> legalMoves(GameState s, int seat) {
    if (s.phase != Phase.playing || s.turn != seat) return const [];
    return legalFromHand(s.hands[seat], s.leadSuit);
  }

  static List<PlayingCard> legalFromHand(List<PlayingCard> hand, Suit? lead) {
    if (lead == null) return List.of(hand);
    final follow = hand.where((c) => c.suit == lead).toList();
    return follow.isEmpty ? List.of(hand) : follow;
  }

  /// Index in [plays] of the winning card.
  static int winningIndex(List<TrickPlay> plays, Suit? trump) {
    var best = 0;
    for (var i = 1; i < plays.length; i++) {
      if (beats(plays[i].card, plays[best].card, plays.first.card.suit, trump)) best = i;
    }
    return best;
  }

  /// Does [a] beat the currently-winning [b] given the lead suit and trump?
  static bool beats(PlayingCard a, PlayingCard b, Suit lead, Suit? trump) {
    if (a.suit == b.suit) return a.rank > b.rank;
    if (trump != null && a.suit == trump) return true;
    if (trump != null && b.suit == trump) return false;
    if (a.suit == lead) return true;
    return false;
  }

  static int trickWinnerSeat(List<TrickPlay> plays, Suit? trump) => plays[winningIndex(plays, trump)].seat;

  static GameState play(GameState state, int seat, PlayingCard card) {
    if (state.phase != Phase.playing) throw IllegalMove('not playing phase');
    if (state.turn != seat) throw IllegalMove('not your turn');
    if (!state.hands[seat].contains(card)) throw IllegalMove('card not in hand');
    final legal = legalMoves(state, seat);
    if (!legal.contains(card)) throw IllegalMove('must follow suit');
    final s = state.copy();
    final lead = s.leadSuit;
    if (lead != null && card.suit != lead) s.voids[seat].add(lead);
    s.hands[seat].remove(card);
    s.trick.add(TrickPlay(seat, card));
    s.played.add(card);
    if (s.trick.length == 4) {
      s.phase = Phase.trickComplete;
      s.turn = -1;
    } else {
      s.turn = nextSeat(seat);
    }
    return s;
  }

  /// Resolves a complete trick; may end the round (and the match).
  static GameState collectTrick(GameState state) {
    if (state.phase != Phase.trickComplete) throw IllegalMove('trick not complete');
    final s = state.copy();
    final winner = trickWinnerSeat(s.trick, s.trump);
    s.tricksWon[teamOf(winner)]++;
    s.tricksBySeat[winner]++;
    s.lastTrick = List.of(s.trick);
    s.lastTrickWinner = winner;
    s.trick = [];
    s.trickNumber++;
    s.leader = winner;
    s.turn = winner;
    s.phase = Phase.playing;
    final w = s.tricksWon[0] >= tricksToWinRound ? 0 : (s.tricksWon[1] >= tricksToWinRound ? 1 : -1);
    if (w >= 0) {
      final loser = 1 - w;
      final kot = s.tricksWon[loser] == 0;
      final hakemTeam = teamOf(s.hakem);
      final points = scoreFor(winnerTeam: w, hakemTeam: hakemTeam, loserTricks: s.tricksWon[loser]);
      s.scores[w] += points;
      s.lastResult = RoundResult(
        winnerTeam: w,
        points: points,
        kot: kot,
        hakemKot: kot && w != hakemTeam,
        hakem: s.hakem,
        tricks: List.of(s.tricksWon),
        roundNumber: s.roundNumber,
      );
      s.turn = -1;
      s.phase = s.matchWinner != null ? Phase.gameOver : Phase.roundOver;
    }
    return s;
  }

  /// 1 point for a normal win, 2 for kot (7-0), 3 when the hakem's team is kot.
  static int scoreFor({required int winnerTeam, required int hakemTeam, required int loserTricks}) {
    if (loserTricks > 0) return 1;
    return winnerTeam == hakemTeam ? 2 : 3;
  }

  /// Who becomes hakem next: stays if the hakem team won, else passes to the
  /// player on the hakem's right (next counter-clockwise).
  static int nextHakem(int hakem, int roundWinnerTeam) =>
      teamOf(hakem) == roundWinnerTeam ? hakem : nextSeat(hakem);

  /// Prepares the next round (new hakem if needed) and deals the first five.
  static GameState nextRound(GameState state, {List<PlayingCard>? presetDeck}) {
    if (state.phase != Phase.roundOver) throw IllegalMove('round not over');
    final s = state.copy();
    s.hakem = nextHakem(s.hakem, s.lastResult!.winnerTeam);
    return dealFirstFive(s, presetDeck: presetDeck);
  }

  /// Hand sorted for display: trump suit first, then alternating colours, rank desc.
  static List<PlayingCard> sortHand(List<PlayingCard> hand, Suit? trump) {
    List<Suit> order;
    if (trump == null) {
      order = [Suit.spades, Suit.hearts, Suit.clubs, Suit.diamonds];
    } else {
      final others = Suit.values.where((x) => x != trump).toList();
      // alternate colours after trump where possible
      final opp = others.where((x) => x.isRed != trump.isRed).toList();
      final same = others.where((x) => x.isRed == trump.isRed).toList();
      order = [trump];
      if (opp.isNotEmpty) order.add(opp.removeAt(0));
      if (same.isNotEmpty) order.add(same.removeAt(0));
      order.addAll(opp);
      order.addAll(same);
    }
    final sorted = List.of(hand);
    sorted.sort((a, b) {
      final sa = order.indexOf(a.suit), sb = order.indexOf(b.suit);
      if (sa != sb) return sa.compareTo(sb);
      return b.rank.compareTo(a.rank);
    });
    return sorted;
  }
}
