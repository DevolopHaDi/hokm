// Bot AI for Hokm. Pure Dart. Uses only information a real player would have:
// own hand, cards played so far, the current trick and publicly revealed voids.
import 'cards.dart';
import 'engine.dart';
import 'game_state.dart';

enum BotLevel { easy, medium, pro }

extension BotLevelFa on BotLevel {
  String get faName => const ['آسان', 'متوسط', 'حرفه‌ای'][index];
}

/// Tunables (overridable from the server's remote config without an app update).
class BotTuning {
  final double mistakeRate; // chance to play a random legal card
  final double minDelay; // seconds
  final double maxDelay;
  const BotTuning({required this.mistakeRate, this.minDelay = 0.6, this.maxDelay = 1.2});

  static BotTuning defaults(BotLevel l) => switch (l) {
        BotLevel.easy => const BotTuning(mistakeRate: 0.45),
        BotLevel.medium => const BotTuning(mistakeRate: 0.12),
        BotLevel.pro => const BotTuning(mistakeRate: 0.0),
      };

  factory BotTuning.fromJson(Map j, BotLevel l) {
    final d = defaults(l);
    return BotTuning(
      mistakeRate: (j['mistake_rate'] as num?)?.toDouble() ?? d.mistakeRate,
      minDelay: (j['min_delay'] as num?)?.toDouble() ?? d.minDelay,
      maxDelay: (j['max_delay'] as num?)?.toDouble() ?? d.maxDelay,
    );
  }
}

class HokmBot {
  final BotLevel level;
  final BotTuning tuning;
  final Rng rng;
  HokmBot(this.level, {BotTuning? tuning, int seed = 99})
      : tuning = tuning ?? BotTuning.defaults(level),
        rng = Rng(seed);

  // ---------------------------------------------------------------- trump
  /// Picks the suit with the most cards and the most strength among the first 5.
  static Suit chooseTrump(List<PlayingCard> five) {
    double score(Suit s) {
      final cs = five.where((c) => c.suit == s);
      var v = cs.length * 10.0;
      for (final c in cs) {
        v += switch (c.rank) { 14 => 5, 13 => 4, 12 => 3, 11 => 2, 10 => 1.2, _ => c.rank / 20 };
      }
      return v;
    }

    var best = Suit.spades;
    var bestScore = -1.0;
    for (final s in Suit.values) {
      final v = score(s);
      if (v > bestScore) {
        bestScore = v;
        best = s;
      }
    }
    return best;
  }

  // ---------------------------------------------------------------- play
  PlayingCard chooseCard(GameState s, int seat) {
    final legal = HokmEngine.legalMoves(s, seat);
    if (legal.isEmpty) throw StateError('bot has no legal move');
    if (legal.length == 1) return legal.first;
    if (tuning.mistakeRate > 0 && rng.nextDouble() < tuning.mistakeRate) {
      return legal[rng.nextInt(legal.length)];
    }
    return switch (level) {
      BotLevel.easy => _medium(s, seat, legal),
      BotLevel.medium => _medium(s, seat, legal),
      BotLevel.pro => _pro(s, seat, legal),
    };
  }

  /// Best move suggestion for hints (always pro quality, no mistakes).
  static PlayingCard suggest(GameState s, int seat) {
    final legal = HokmEngine.legalMoves(s, seat);
    if (legal.length == 1) return legal.first;
    return HokmBot(BotLevel.pro)._pro(s, seat, legal);
  }

  static PlayingCard _lowest(Iterable<PlayingCard> cs, Suit? trump) {
    // lowest rank, preferring non-trump
    final l = cs.toList()
      ..sort((a, b) {
        final at = a.suit == trump ? 1 : 0, bt = b.suit == trump ? 1 : 0;
        if (at != bt) return at.compareTo(bt);
        return a.rank.compareTo(b.rank);
      });
    return l.first;
  }

  static PlayingCard _highest(Iterable<PlayingCard> cs) =>
      cs.reduce((a, b) => a.rank >= b.rank ? a : b);

  // -------------------------------------------------------------- medium
  PlayingCard _medium(GameState s, int seat, List<PlayingCard> legal) {
    final trump = s.trump;
    if (s.trick.isEmpty) {
      final aces = legal.where((c) => c.rank == 14 && c.suit != trump).toList();
      if (aces.isNotEmpty) return aces.first;
      final nonTrump = legal.where((c) => c.suit != trump).toList();
      if (nonTrump.isEmpty) return _highest(legal);
      // lowest from the longest non-trump suit
      final bySuit = <Suit, List<PlayingCard>>{};
      for (final c in nonTrump) {
        bySuit.putIfAbsent(c.suit, () => []).add(c);
      }
      final longest = bySuit.values.reduce((a, b) => a.length >= b.length ? a : b);
      return _lowest(longest, trump);
    }
    final wi = HokmEngine.winningIndex(s.trick, trump);
    final winner = s.trick[wi];
    final partnerWinning = teamOf(winner.seat) == teamOf(seat);
    final lead = s.leadSuit!;
    final winning = legal.where((c) => HokmEngine.beats(c, winner.card, lead, trump)).toList();
    if (partnerWinning || winning.isEmpty) return _lowest(legal, trump);
    final isLast = s.trick.length == 3;
    if (isLast) return _lowest(winning, trump);
    final following = winning.where((c) => c.suit == lead).toList();
    if (following.isNotEmpty) return _highest(following);
    return _lowest(winning, trump);
  }

  // ----------------------------------------------------------------- pro
  PlayingCard _pro(GameState s, int seat, List<PlayingCard> legal) {
    final k = _Knowledge(s, seat);
    final trump = s.trump;
    final hand = s.hands[seat];
    final me = teamOf(seat);
    final partner = partnerOf(seat);
    final opps = [nextSeat(seat), (seat + 3) % 4];

    // ---------------------------------------------------- leading
    if (s.trick.isEmpty) {
      final myTrumps = hand.where((c) => c.suit == trump).toList();
      final outTrumps = k.unseenCount(trump);
      final oppsMayTrump = opps.any((o) => !s.voids[o].contains(trump));
      // 1. pull trumps when long in trump and holding the master trump
      if (trump != null && outTrumps > 0 && myTrumps.length >= 4 && oppsMayTrump) {
        final masters = myTrumps.where(k.isMaster).toList();
        if (masters.isNotEmpty) return _highest(masters);
      }
      // 2. cash a master side card that opponents cannot ruff
      final safeMasters = legal.where((c) {
        if (c.suit == trump) return false;
        if (!k.isMaster(c)) return false;
        return !opps.any((o) => s.voids[o].contains(c.suit) && !s.voids[o].contains(trump) && outTrumps > 0);
      }).toList();
      if (safeMasters.isNotEmpty) {
        // prefer suits where we hold fewer cards (keep length for later)
        safeMasters.sort((a, b) => k.countIn(hand, a.suit).compareTo(k.countIn(hand, b.suit)));
        return safeMasters.first;
      }
      // 3. lead a suit the partner can ruff (partner void, partner may still have trump)
      if (trump != null) {
        for (final c in legal) {
          if (c.suit == trump) continue;
          final partnerRuffs = s.voids[partner].contains(c.suit) && !s.voids[partner].contains(trump);
          final oppsOverruff = opps.any((o) => s.voids[o].contains(c.suit) && !s.voids[o].contains(trump));
          if (partnerRuffs && !oppsOverruff) {
            return _lowest(legal.where((x) => x.suit == c.suit), trump);
          }
        }
      }
      // 4. low card from the longest safe side suit
      final candidates = legal.where((c) => c.suit != trump && !opps.any((o) => s.voids[o].contains(c.suit))).toList();
      final pool = candidates.isNotEmpty ? candidates : legal.where((c) => c.suit != trump).toList();
      if (pool.isNotEmpty) {
        final bySuit = <Suit, List<PlayingCard>>{};
        for (final c in pool) {
          bySuit.putIfAbsent(c.suit, () => []).add(c);
        }
        // avoid leading away from an unprotected king/queen: score suits
        Suit? bestSuit;
        var best = -999.0;
        bySuit.forEach((suit, cs) {
          var v = cs.length * 2.0;
          final low = cs.map((c) => c.rank).reduce((a, b) => a < b ? a : b);
          v -= low / 7;
          if (cs.length <= 2 && cs.any((c) => c.rank >= 12 && !k.isMaster(c))) v -= 3;
          if (v > best) {
            best = v;
            bestSuit = suit;
          }
        });
        return _lowest(bySuit[bestSuit]!, trump);
      }
      // only trumps left
      final masters = legal.where(k.isMaster).toList();
      return masters.isNotEmpty ? _highest(masters) : _lowest(legal, trump);
    }

    // ---------------------------------------------------- following
    final lead = s.leadSuit!;
    final wi = HokmEngine.winningIndex(s.trick, trump);
    final winner = s.trick[wi];
    final partnerWinning = teamOf(winner.seat) == me;
    final isLast = s.trick.length == 3;
    final toPlayAfter = [for (var i = 1; i < 4 - s.trick.length; i++) (seat + i) % 4];
    final oppsAfter = toPlayAfter.where((p) => teamOf(p) != me).toList();
    final canFollow = legal.first.suit == lead && hand.any((c) => c.suit == lead);

    bool secure(PlayingCard c) {
      // will [c] (currently winning) survive the remaining opponents?
      for (final o in oppsAfter) {
        final oVoidLead = s.voids[o].contains(lead);
        if (c.suit == lead) {
          if (!oVoidLead && k.unseenHigher(c).isNotEmpty) return false;
          if (trump != null && lead != trump && k.unseenCount(trump) > 0 && !s.voids[o].contains(trump)) {
            // opponent could be void in lead and ruff; only a risk when known void
            if (oVoidLead) return false;
          }
        } else if (c.suit == trump) {
          if (k.unseenHigher(c).isNotEmpty && (oVoidLead || lead == trump) && !s.voids[o].contains(trump)) return false;
        }
      }
      return true;
    }

    final winningCards = legal.where((c) => HokmEngine.beats(c, winner.card, lead, trump)).toList();

    if (partnerWinning) {
      if (isLast || secure(winner.card)) {
        // never put a big card on partner's sure trick
        return canFollow ? _lowest(legal, trump) : _discard(legal, k, trump, hand);
      }
      // partner's card is vulnerable: cover with a master if we have one cheaply
      final covering = winningCards.where((c) => c.suit == lead && k.isMaster(c)).toList();
      if (covering.isNotEmpty) return _lowestRank(covering);
      return canFollow ? _lowest(legal, trump) : _discard(legal, k, trump, hand);
    }

    // opponent currently winning
    if (winningCards.isEmpty) {
      return canFollow ? _lowest(legal, trump) : _discard(legal, k, trump, hand);
    }
    if (isLast) return _lowestRank(winningCards, preferNonTrump: true, trump: trump);
    if (canFollow) {
      final masters = winningCards.where(k.isMaster).toList();
      if (masters.isNotEmpty) {
        // win cheaply with a master unless an opponent after us might ruff
        final ruffRisk = oppsAfter.any((o) => s.voids[o].contains(lead) && !s.voids[o].contains(trump)) &&
            trump != lead &&
            k.unseenCount(trump) > 0;
        if (!ruffRisk) return _lowestRank(masters);
      }
      // partner still to play after us? then play low and let partner try
      final partnerAfter = toPlayAfter.contains(partner);
      if (partnerAfter && s.trick.length == 1) {
        return _lowest(legal, trump);
      }
      return _highest(winningCards);
    }
    // cannot follow: ruff with the smallest trump that holds against over-ruffs
    final trumps = winningCards.where((c) => c.suit == trump).toList()..sort((a, b) => a.rank.compareTo(b.rank));
    if (trumps.isNotEmpty) {
      // partner is next-but-one, can ruff too and the opponent card isn't a master: save our trump
      final partnerAfter = toPlayAfter.contains(partner);
      if (partnerAfter && s.trick.length == 1 && !k.isMaster(winner.card) && _partnerLikelyRuffs(s, partner, lead) &&
          oppsAfter.isEmpty) {
        return _discard(legal, k, trump, hand);
      }
      final overRuffers = oppsAfter.where((o) => s.voids[o].contains(lead) && !s.voids[o].contains(trump));
      if (overRuffers.isNotEmpty) {
        final safe = trumps.where((t) => k.unseenHigher(t).isEmpty).toList();
        if (safe.isNotEmpty) return safe.first;
      }
      return trumps.first;
    }
    return _discard(legal, k, trump, hand);
  }

  static bool _partnerLikelyRuffs(GameState s, int partner, Suit lead) =>
      s.voids[partner].contains(lead) && !s.voids[partner].contains(s.trump);

  static PlayingCard _lowestRank(List<PlayingCard> cs, {bool preferNonTrump = false, Suit? trump}) {
    final l = List.of(cs)
      ..sort((a, b) {
        if (preferNonTrump) {
          final at = a.suit == trump ? 1 : 0, bt = b.suit == trump ? 1 : 0;
          if (at != bt) return at.compareTo(bt);
        }
        return a.rank.compareTo(b.rank);
      });
    return l.first;
  }

  /// Throw away the least useful card: never a trump if avoidable, never a
  /// master; prefer creating a void in a short suit.
  static PlayingCard _discard(List<PlayingCard> legal, _Knowledge k, Suit? trump, List<PlayingCard> hand) {
    final nonTrump = legal.where((c) => c.suit != trump).toList();
    if (nonTrump.isEmpty) return _lowestRank(legal);
    double cost(PlayingCard c) {
      var v = c.rank.toDouble();
      if (k.isMaster(c)) v += 20;
      final len = k.countIn(hand, c.suit);
      if (len == 1) v -= 3; // creating a void is valuable
      return v;
    }

    nonTrump.sort((a, b) => cost(a).compareTo(cost(b)));
    return nonTrump.first;
  }
}

/// Card counting helper.
class _Knowledge {
  final GameState s;
  final int seat;
  late final Set<int> _gone; // played or in my hand
  _Knowledge(this.s, this.seat) {
    _gone = {for (final c in s.played) c.id, for (final c in s.hands[seat]) c.id};
  }

  /// Unseen cards of [suit] (possibly held by others).
  int unseenCount(Suit? suit) {
    if (suit == null) return 0;
    var n = 0;
    for (var r = 2; r <= 14; r++) {
      if (!_gone.contains(PlayingCard(suit, r).id)) n++;
    }
    return n;
  }

  List<PlayingCard> unseenHigher(PlayingCard c) => [
        for (var r = c.rank + 1; r <= 14; r++)
          if (!_gone.contains(PlayingCard(c.suit, r).id)) PlayingCard(c.suit, r)
      ];

  /// No unseen card of the same suit outranks [c].
  bool isMaster(PlayingCard c) => unseenHigher(c).isEmpty;

  int countIn(List<PlayingCard> hand, Suit suit) => hand.where((c) => c.suit == suit).length;
}
