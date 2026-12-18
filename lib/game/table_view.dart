import '../engine/ai.dart';
import '../engine/cards.dart';
import '../engine/engine.dart';
import '../engine/game_state.dart';
import '../services/profile.dart';

enum GameMode { solo, passAndPlay, tutorial }

/// Presentation stages (what the table is animating / waiting for).
enum Stage {
  idle,
  hakemDraw, // cards dealt face-up until the first ace
  gather, // cards fly back to the deck & shuffle
  dealing,
  trumpChoice, // waiting for the human hakem
  trumpReveal,
  playing,
  collecting, // trick slides to the winner
  roundSummary,
  gameOver,
}

enum Mood { neutral, thinking, happy, sad }

class Emote {
  final String text;
  final int key;
  const Emote(this.text, this.key);
}

/// Everything the table UI needs. Mutable for convenience; the controller
/// emits a fresh shallow copy on every change.
class TableView {
  GameState game;
  GameMode mode;
  BotLevel level;
  Stage stage;
  int viewSeat;
  List<int> humanSeats;
  int dealt; // number of cards of game.dealOrder that already flew out
  int drawShown; // hakem selection cards shown
  int? selected; // selected card id (human)
  int? hint; // suggested card id
  Map<int, int> wonBy; // card id -> seat that won it
  Map<int, Emote> emotes;
  Map<int, Mood> moods;
  int fxTrumpReveal = 0;
  int fxTrumpCut = 0;
  int fxCutSeat = -1;
  int fxKot = 0;
  bool kotForUs = false;
  int fxConfetti = 0;
  int fxShake = 0;
  int fxAce = 0;
  int fxShuffle = 0;
  bool hider = false;
  int hiderSeat = -1;
  int turnStartMs = 0;
  int turnMs = 0;
  int humanCutsRound = 0;
  String? coach; // tutorial message
  int coachKey = 0;
  Set<String> coachSeen;
  Reward? roundReward;
  Reward? gameReward;
  bool paused = false;
  bool trickLocked = false; // human cannot play while true

  TableView({
    required this.game,
    required this.mode,
    required this.level,
    this.stage = Stage.idle,
    this.viewSeat = 0,
    this.humanSeats = const [0],
    this.dealt = 0,
    this.drawShown = 0,
    this.selected,
    this.hint,
    Map<int, int>? wonBy,
    Map<int, Emote>? emotes,
    Map<int, Mood>? moods,
    Set<String>? coachSeen,
  })  : wonBy = wonBy ?? {},
        emotes = emotes ?? {},
        moods = moods ?? {},
        coachSeen = coachSeen ?? {};

  TableView copy() {
    final v = TableView(
      game: game,
      mode: mode,
      level: level,
      stage: stage,
      viewSeat: viewSeat,
      humanSeats: humanSeats,
      dealt: dealt,
      drawShown: drawShown,
      selected: selected,
      hint: hint,
      wonBy: wonBy,
      emotes: emotes,
      moods: moods,
      coachSeen: coachSeen,
    );
    v
      ..fxTrumpReveal = fxTrumpReveal
      ..fxTrumpCut = fxTrumpCut
      ..fxCutSeat = fxCutSeat
      ..fxKot = fxKot
      ..kotForUs = kotForUs
      ..fxConfetti = fxConfetti
      ..fxShake = fxShake
      ..fxAce = fxAce
      ..fxShuffle = fxShuffle
      ..hider = hider
      ..hiderSeat = hiderSeat
      ..turnStartMs = turnStartMs
      ..turnMs = turnMs
      ..humanCutsRound = humanCutsRound
      ..coach = coach
      ..coachKey = coachKey
      ..roundReward = roundReward
      ..gameReward = gameReward
      ..paused = paused
      ..trickLocked = trickLocked;
    return v;
  }

  bool isHuman(int seat) => humanSeats.contains(seat);

  /// Team shown as "ما" (us) — the team of the seat currently at the bottom.
  int get usTeam => teamOf(viewSeat);

  /// Position on screen: 0 bottom, 1 right, 2 top, 3 left.
  int pos(int seat) => (seat - viewSeat + 4) % 4;

  bool get humanTurn =>
      stage == Stage.playing && game.phase == Phase.playing && isHuman(game.turn) && game.turn == viewSeat && !hider;

  List<PlayingCard> get legalForViewer =>
      humanTurn ? HokmEngine.legalMoves(game, viewSeat) : const [];

  Map<String, dynamic> toJson() => {
        'game': game.toJson(),
        'mode': mode.index,
        'level': level.index,
        'view': viewSeat,
        'humans': humanSeats,
        'wonBy': wonBy.map((k, v) => MapEntry('$k', v)),
        'cuts': humanCutsRound,
        'coachSeen': coachSeen.toList(),
      };

  static TableView fromJson(Map<String, dynamic> j) {
    final v = TableView(
      game: GameState.fromJson(j['game'] as Map),
      mode: GameMode.values[j['mode'] as int],
      level: BotLevel.values[j['level'] as int],
      viewSeat: j['view'] as int? ?? 0,
      humanSeats: List<int>.from(j['humans'] as List? ?? [0]),
      wonBy: ((j['wonBy'] as Map?) ?? {}).map((k, v) => MapEntry(int.parse('$k'), v as int)),
      coachSeen: {...((j['coachSeen'] as List?) ?? []).cast<String>()},
    );
    v.humanCutsRound = j['cuts'] as int? ?? 0;
    return v;
  }
}

