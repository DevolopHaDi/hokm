// Pure Dart game state. Fully JSON-serializable so it can be autosaved and,
// later, synchronised by an authoritative online server (Edge Function).
import 'cards.dart';

/// Seats are numbered counter-clockwise: 0 = bottom (local player), 1 = right,
/// 2 = top (partner of 0), 3 = left. Teams: 0 = seats {0,2}, 1 = seats {1,3}.
int teamOf(int seat) => seat % 2;
int nextSeat(int seat) => (seat + 1) % 4;
int partnerOf(int seat) => (seat + 2) % 4;

enum Phase {
  /// Cards are dealt one by one face up until the first ace → hakem.
  selectingHakem,

  /// First 5 cards dealt to everyone; hakem must choose trump.
  choosingTrump,

  /// Tricks are being played.
  playing,

  /// 4 cards on the table, waiting for [HokmEngine.collectTrick].
  trickComplete,

  /// One team reached 7 tricks.
  roundOver,

  /// One team reached the target score.
  gameOver,
}

class TrickPlay {
  final int seat;
  final PlayingCard card;
  const TrickPlay(this.seat, this.card);
  Map<String, dynamic> toJson() => {'s': seat, 'c': card.id};
  factory TrickPlay.fromJson(Map j) => TrickPlay(j['s'] as int, PlayingCard.fromId(j['c'] as int));
}

class RoundResult {
  final int winnerTeam;
  final int points;
  final bool kot;
  final bool hakemKot; // the hakem's team was beaten 7-0 (worth 3)
  final int hakem;
  final List<int> tricks;
  final int roundNumber;
  const RoundResult({
    required this.winnerTeam,
    required this.points,
    required this.kot,
    required this.hakemKot,
    required this.hakem,
    required this.tricks,
    required this.roundNumber,
  });
  Map<String, dynamic> toJson() => {
        'w': winnerTeam,
        'p': points,
        'k': kot,
        'hk': hakemKot,
        'h': hakem,
        't': tricks,
        'r': roundNumber,
      };
  factory RoundResult.fromJson(Map j) => RoundResult(
        winnerTeam: j['w'] as int,
        points: j['p'] as int,
        kot: j['k'] as bool,
        hakemKot: j['hk'] as bool,
        hakem: j['h'] as int,
        tricks: List<int>.from(j['t'] as List),
        roundNumber: j['r'] as int,
      );
}

class GameState {
  int targetScore;
  List<int> scores; // per team
  Phase phase;
  int hakem; // -1 before selection
  Suit? trump;
  List<List<PlayingCard>> hands;
  List<PlayingCard> stock; // cards not yet dealt this round (top = index 0)
  List<TrickPlay> trick;
  int leader;
  int turn;
  List<int> tricksWon; // per team this round
  List<int> tricksBySeat; // per seat this round (for stats/emotes)
  List<TrickPlay> lastTrick;
  int lastTrickWinner;
  List<PlayingCard> played; // all cards played this round
  List<Set<Suit>> voids; // public knowledge: suits each seat is known to lack
  List<TrickPlay> hakemDraw; // cards drawn face-up to select the hakem
  List<int> dealOrder; // card ids in the order they were dealt (for animation)
  int roundNumber;
  RoundResult? lastResult;
  int rngState;
  int trickNumber; // 0..12

  GameState({
    required this.targetScore,
    required this.scores,
    required this.phase,
    required this.hakem,
    required this.trump,
    required this.hands,
    required this.stock,
    required this.trick,
    required this.leader,
    required this.turn,
    required this.tricksWon,
    required this.tricksBySeat,
    required this.lastTrick,
    required this.lastTrickWinner,
    required this.played,
    required this.voids,
    required this.hakemDraw,
    required this.dealOrder,
    required this.roundNumber,
    required this.lastResult,
    required this.rngState,
    required this.trickNumber,
  });

  factory GameState.initial({int targetScore = 7, int seed = 1}) => GameState(
        targetScore: targetScore,
        scores: [0, 0],
        phase: Phase.selectingHakem,
        hakem: -1,
        trump: null,
        hands: [[], [], [], []],
        stock: [],
        trick: [],
        leader: 0,
        turn: 0,
        tricksWon: [0, 0],
        tricksBySeat: [0, 0, 0, 0],
        lastTrick: [],
        lastTrickWinner: -1,
        played: [],
        voids: [{}, {}, {}, {}],
        hakemDraw: [],
        dealOrder: [],
        roundNumber: 0,
        lastResult: null,
        rngState: seed,
        trickNumber: 0,
      );

  GameState copy() => GameState(
        targetScore: targetScore,
        scores: List.of(scores),
        phase: phase,
        hakem: hakem,
        trump: trump,
        hands: [for (final h in hands) List.of(h)],
        stock: List.of(stock),
        trick: List.of(trick),
        leader: leader,
        turn: turn,
        tricksWon: List.of(tricksWon),
        tricksBySeat: List.of(tricksBySeat),
        lastTrick: List.of(lastTrick),
        lastTrickWinner: lastTrickWinner,
        played: List.of(played),
        voids: [for (final v in voids) Set.of(v)],
        hakemDraw: List.of(hakemDraw),
        dealOrder: List.of(dealOrder),
        roundNumber: roundNumber,
        lastResult: lastResult,
        rngState: rngState,
        trickNumber: trickNumber,
      );

  Suit? get leadSuit => trick.isEmpty ? null : trick.first.card.suit;
  int get hakemTeam => hakem < 0 ? -1 : teamOf(hakem);
  int? get matchWinner {
    if (scores[0] >= targetScore) return 0;
    if (scores[1] >= targetScore) return 1;
    return null;
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'target': targetScore,
        'scores': scores,
        'phase': phase.index,
        'hakem': hakem,
        'trump': trump?.index,
        'hands': [for (final h in hands) h.map((c) => c.id).toList()],
        'stock': stock.map((c) => c.id).toList(),
        'trick': trick.map((t) => t.toJson()).toList(),
        'leader': leader,
        'turn': turn,
        'tricksWon': tricksWon,
        'tricksBySeat': tricksBySeat,
        'lastTrick': lastTrick.map((t) => t.toJson()).toList(),
        'lastTrickWinner': lastTrickWinner,
        'played': played.map((c) => c.id).toList(),
        'voids': [for (final v in voids) v.map((s) => s.index).toList()],
        'hakemDraw': hakemDraw.map((t) => t.toJson()).toList(),
        'dealOrder': dealOrder,
        'round': roundNumber,
        'lastResult': lastResult?.toJson(),
        'rng': rngState,
        'trickNo': trickNumber,
      };

  factory GameState.fromJson(Map j) {
    List<PlayingCard> cards(dynamic l) => [for (final i in (l as List)) PlayingCard.fromId(i as int)];
    List<TrickPlay> plays(dynamic l) => [for (final m in (l as List)) TrickPlay.fromJson(m as Map)];
    return GameState(
      targetScore: j['target'] as int,
      scores: List<int>.from(j['scores'] as List),
      phase: Phase.values[j['phase'] as int],
      hakem: j['hakem'] as int,
      trump: j['trump'] == null ? null : Suit.values[j['trump'] as int],
      hands: [for (final h in (j['hands'] as List)) cards(h)],
      stock: cards(j['stock']),
      trick: plays(j['trick']),
      leader: j['leader'] as int,
      turn: j['turn'] as int,
      tricksWon: List<int>.from(j['tricksWon'] as List),
      tricksBySeat: List<int>.from(j['tricksBySeat'] as List),
      lastTrick: plays(j['lastTrick']),
      lastTrickWinner: j['lastTrickWinner'] as int,
      played: cards(j['played']),
      voids: [
        for (final v in (j['voids'] as List)) {for (final s in (v as List)) Suit.values[s as int]}
      ],
      hakemDraw: plays(j['hakemDraw']),
      dealOrder: List<int>.from(j['dealOrder'] as List),
      roundNumber: j['round'] as int,
      lastResult: j['lastResult'] == null ? null : RoundResult.fromJson(j['lastResult'] as Map),
      rngState: j['rng'] as int,
      trickNumber: (j['trickNo'] ?? 0) as int,
    );
  }
}
