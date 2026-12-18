// Pure Dart (no Flutter imports) — shared by the app and (later) online server logic.

enum Suit { spades, hearts, diamonds, clubs }

extension SuitX on Suit {
  String get symbol => const ['♠', '♥', '♦', '♣'][index];
  String get faName => const ['پیک', 'دل', 'خشت', 'گشنیز'][index];
  bool get isRed => this == Suit.hearts || this == Suit.diamonds;
}

/// A playing card. [rank] is 2..14 (11=J, 12=Q, 13=K, 14=A).
class PlayingCard implements Comparable<PlayingCard> {
  final Suit suit;
  final int rank;
  const PlayingCard(this.suit, this.rank);

  /// Stable id 0..51.
  int get id => suit.index * 13 + (rank - 2);
  factory PlayingCard.fromId(int id) => PlayingCard(Suit.values[id ~/ 13], id % 13 + 2);

  String get rankLabel {
    switch (rank) {
      case 14:
        return 'A';
      case 13:
        return 'K';
      case 12:
        return 'Q';
      case 11:
        return 'J';
      default:
        return '$rank';
    }
  }

  bool get isAce => rank == 14;

  @override
  bool operator ==(Object other) => other is PlayingCard && other.id == id;
  @override
  int get hashCode => id;
  @override
  int compareTo(PlayingCard o) => id.compareTo(o.id);
  @override
  String toString() => '$rankLabel${suit.symbol}';

  static List<PlayingCard> fullDeck() => [for (var i = 0; i < 52; i++) PlayingCard.fromId(i)];
}

/// Small deterministic PRNG (mulberry32) so games are reproducible & serializable.
class Rng {
  int _s;
  Rng(int seed) : _s = seed & 0xFFFFFFFF;
  int get state => _s;
  set state(int v) => _s = v & 0xFFFFFFFF;

  int nextInt(int max) {
    _s = (_s + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _s;
    t = _imul(t ^ (t >> 15), t | 1);
    t ^= (t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF;
    t = (t ^ (t >> 14)) & 0xFFFFFFFF;
    return t % max;
  }

  double nextDouble() => nextInt(1 << 30) / (1 << 30);

  static int _imul(int a, int b) => (a * b) & 0xFFFFFFFF;

  void shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final t = list[i];
      list[i] = list[j];
      list[j] = t;
    }
  }
}
