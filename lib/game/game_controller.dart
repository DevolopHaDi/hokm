import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/remote_content.dart';
import '../backend/supabase_service.dart';
import '../engine/ai.dart';
import '../engine/cards.dart';
import '../engine/engine.dart';
import '../engine/game_state.dart';
import '../services/audio.dart';
import '../services/profile.dart';
import '../services/settings.dart';
import '../services/storage.dart';
import 'table_view.dart';

const botNames = ['شما', 'بهرام', 'آرش', 'شیرین'];
const passNames = ['بازیکن ۱', 'بازیکن ۲', 'آرش', 'شیرین'];

String seatName(TableView v, int seat) {
  if (v.mode == GameMode.passAndPlay) return passNames[seat];
  return botNames[seat];
}

/// Drives the pure engine with timed, animated presentation steps.
/// Every async sequence carries a generation token so that leaving the table
/// or starting a new game instantly cancels pending steps.
class GameController extends Notifier<TableView?> {
  int _gen = 0;
  Timer? _turnTimer;
  final _rnd = Random();
  List<HokmBot> _bots = [];
  int _emoteKey = 0;

  @override
  TableView? build() {
    ref.onDispose(() {
      _gen++;
      _turnTimer?.cancel();
    });
    return null;
  }

  TableView get _v => state!;
  void _emit() => state = _v.copy();
  Settings get _settings => ref.read(settingsProvider);
  double get _speed => _settings.botSpeed.factor;

  void _save() {
    final v = state;
    if (v == null || v.mode == GameMode.tutorial) return;
    if (v.game.phase == Phase.gameOver) {
      Storage.delete(StoreKeys.savedGame);
    } else {
      Storage.writeMap(StoreKeys.savedGame, v.toJson());
    }
  }

  static bool hasSavedGame() {
    final m = Storage.readMap(StoreKeys.savedGame);
    if (m == null) return false;
    try {
      final v = TableView.fromJson(m);
      return v.game.phase != Phase.gameOver;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _wait(int ms, int gen) async {
    await Future<void>.delayed(Duration(milliseconds: ms));
    while (state?.paused == true && gen == _gen) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return gen == _gen && state != null;
  }

  void _makeBots(BotLevel level) {
    final tuning = ref.read(remoteProvider).tuning(level);
    _bots = [for (var i = 0; i < 4; i++) HokmBot(level, tuning: tuning, seed: _rnd.nextInt(1 << 30))];
  }

  // ===================================================================== API
  void startNew({required GameMode mode, BotLevel? level, int? target}) {
    _gen++;
    _turnTimer?.cancel();
    final s = _settings;
    final lvl = mode == GameMode.tutorial ? BotLevel.easy : (level ?? s.level);
    final seed = _rnd.nextInt(1 << 30);
    GameState game;
    if (mode == GameMode.tutorial) {
      // scripted hakem draw: the player gets the ace
      game = GameState.initial(targetScore: 1, seed: 2026);
      game.hakemDraw = [
        TrickPlay(0, const PlayingCard(Suit.hearts, 7)),
        TrickPlay(1, const PlayingCard(Suit.clubs, 13)),
        TrickPlay(2, const PlayingCard(Suit.diamonds, 3)),
        TrickPlay(3, const PlayingCard(Suit.spades, 9)),
        TrickPlay(0, const PlayingCard(Suit.spades, 14)),
      ];
      game.hakem = 0;
    } else {
      game = HokmEngine.newGame(targetScore: target ?? s.targetScore, seed: seed, firstSeat: _rnd.nextInt(4));
    }
    state = TableView(
      game: game,
      mode: mode,
      level: lvl,
      humanSeats: mode == GameMode.passAndPlay ? const [0, 1] : const [0],
    );
    _makeBots(lvl);
    _save();
    _runHakemDraw(_gen);
  }

  bool resume() {
    final m = Storage.readMap(StoreKeys.savedGame);
    if (m == null) return false;
    TableView v;
    try {
      v = TableView.fromJson(m);
    } catch (_) {
      Storage.delete(StoreKeys.savedGame);
      return false;
    }
    if (v.game.phase == Phase.gameOver) return false;
    _gen++;
    _turnTimer?.cancel();
    state = v;
    _makeBots(v.level);
    final gen = _gen;
    switch (v.game.phase) {
      case Phase.selectingHakem:
        _runHakemDraw(gen);
      case Phase.choosingTrump:
        v.dealt = 20;
        v.stage = Stage.dealing;
        _emit();
        _toTrumpChoice(gen);
      case Phase.playing:
      case Phase.trickComplete:
        v.dealt = 52;
        v.stage = Stage.playing;
        _emit();
        Future.delayed(const Duration(milliseconds: 600), () {
          if (gen == _gen) _scheduleTurn(gen);
        });
      case Phase.roundOver:
        v.dealt = 52;
        v.stage = Stage.roundSummary;
        _emit();
      case Phase.gameOver:
        break;
    }
    return true;
  }

  void leave() {
    _gen++;
    _turnTimer?.cancel();
    _save();
  }

  void setPaused(bool p) {
    if (state == null) return;
    _v.paused = p;
    _emit();
  }

  void humanSelect(int cardId) {
    final v = state;
    if (v == null || !v.humanTurn || v.trickLocked) return;
    final legal = v.legalForViewer;
    final card = PlayingCard.fromId(cardId);
    if (!legal.contains(card)) {
      audio.selectionHaptic();
      return;
    }
    if (v.selected == cardId) {
      humanPlay(cardId);
      return;
    }
    v.selected = cardId;
    audio.play(Sfx.swish, volume: 0.35);
    audio.selectionHaptic();
    _emit();
  }

  void humanPlay(int cardId) {
    final v = state;
    if (v == null || !v.humanTurn || v.trickLocked) return;
    final card = PlayingCard.fromId(cardId);
    if (!v.legalForViewer.contains(card)) return;
    v.trickLocked = true;
    _turnTimer?.cancel();
    _play(_gen, v.viewSeat, card);
  }

  void chooseTrump(Suit s) {
    final v = state;
    if (v == null || v.stage != Stage.trumpChoice || !v.isHuman(v.game.hakem) || v.hider) return;
    if (v.game.phase != Phase.choosingTrump) return;
    _applyTrump(_gen, s);
  }

  void revealHider() {
    final v = state;
    if (v == null || !v.hider) return;
    v.viewSeat = v.hiderSeat;
    v.hider = false;
    _emit();
    if (v.stage == Stage.playing) _scheduleTurn(_gen);
  }

  void nextRound() {
    final v = state;
    if (v == null || v.stage != Stage.roundSummary || v.game.phase != Phase.roundOver) return;
    v.roundReward = null;
    _gatherAndDeal(_gen, nextRound: true);
  }

  void dismissCoach() {
    if (state == null) return;
    _v.coach = null;
    _emit();
  }

  // ============================================================ sequences
  Future<void> _runHakemDraw(int gen) async {
    final v = _v;
    v.stage = Stage.hakemDraw;
    v.drawShown = 0;
    v.dealt = 0;
    _emit();
    if (v.mode == GameMode.tutorial) {
      _coach('welcome', 'به آموزش حکم خوش آمدید! 🎴\nکارت‌ها یکی‌یکی رو پخش می‌شوند تا اولین «آس» بیاید؛ صاحب آس، «حاکم» می‌شود.');
    }
    if (!await _wait(700, gen)) return;
    final draw = v.game.hakemDraw;
    for (var i = 0; i < draw.length; i++) {
      final isAce = i == draw.length - 1;
      if (isAce) {
        if (!await _wait(350, gen)) return;
        v.fxAce++;
        audio.play(Sfx.ace);
        audio.heavyHaptic();
      } else {
        audio.play(Sfx.deal, volume: 0.7);
      }
      v.drawShown = i + 1;
      _emit();
      if (!await _wait(isAce ? 2100 : (260 * _speed).round().clamp(160, 400), gen)) return;
    }
    final h = v.game.hakem;
    if (!v.isHuman(h)) {
      _emote(h, 'حاکم منم! 👑', mood: Mood.happy);
    } else {
      _emote(h, 'حاکم شدید! 👑', mood: Mood.happy);
    }
    if (!await _wait(900, gen)) return;
    await _gatherAndDeal(gen, nextRound: false);
  }

  Future<void> _gatherAndDeal(int gen, {required bool nextRound}) async {
    final v = _v;
    v.stage = Stage.gather;
    v.drawShown = 0;
    v.dealt = 0;
    v.fxShuffle++;
    _emit();
    audio.play(Sfx.shuffle);
    if (!await _wait(1300, gen)) return;
    v.game = nextRound ? HokmEngine.nextRound(v.game) : HokmEngine.dealFirstFive(v.game);
    v.wonBy = {};
    v.humanCutsRound = 0;
    v.stage = Stage.dealing;
    _emit();
    if (nextRound && v.game.hakem != v.game.lastResult!.hakem) {
      final h = v.game.hakem;
      _emote(h, v.isHuman(h) ? 'حاکمی به شما رسید 👑' : 'حاکم شدم 👑', mood: Mood.happy);
    }
    for (var k = 1; k <= 20; k++) {
      v.dealt = k;
      _emit();
      if (k.isOdd) audio.play(Sfx.deal, volume: 0.55);
      if (!await _wait(70, gen)) return;
    }
    _save();
    if (!await _wait(450, gen)) return;
    await _toTrumpChoice(gen);
  }

  Future<void> _toTrumpChoice(int gen) async {
    final v = _v;
    final h = v.game.hakem;
    v.stage = Stage.trumpChoice;
    if (v.isHuman(h)) {
      if (v.mode == GameMode.passAndPlay && v.viewSeat != h) {
        v.hider = true;
        v.hiderSeat = h;
      }
      if (v.mode == GameMode.tutorial) {
        _coach('trump', 'شما حاکم هستید! با دیدن ۵ کارت اول، خالی را «حکم» کنید که بیشتر و قوی‌تر دارید.\nخال پیشنهادی می‌درخشد ✨');
      }
      _emit();
      return;
    }
    v.moods[h] = Mood.thinking;
    _emit();
    if (!await _wait((1500 * _speed).round(), gen)) return;
    final s = HokmBot.chooseTrump(v.game.hands[h]);
    await _applyTrump(gen, s);
  }

  Future<void> _applyTrump(int gen, Suit s) async {
    final v = _v;
    v.game = HokmEngine.chooseTrump(v.game, s);
    v.moods.remove(v.game.hakem);
    v.stage = Stage.trumpReveal;
    v.fxTrumpReveal++;
    v.coach = null;
    _emit();
    audio.play(Sfx.trumpReveal);
    audio.mediumHaptic();
    _save();
    if (!await _wait(2000, gen)) return;
    v.stage = Stage.dealing;
    for (var k = 21; k <= 52; k++) {
      v.dealt = k;
      _emit();
      if (k.isOdd) audio.play(Sfx.deal, volume: 0.5);
      if (!await _wait(42, gen)) return;
    }
    if (!await _wait(400, gen)) return;
    v.stage = Stage.playing;
    _emit();
    _scheduleTurn(gen);
  }

  Future<void> _scheduleTurn(int gen) async {
    if (gen != _gen || state == null) return;
    _turnTimer?.cancel();
    final v = _v;
    final g = v.game;
    if (g.phase == Phase.trickComplete) {
      await _collect(gen);
      return;
    }
    if (g.phase == Phase.roundOver || g.phase == Phase.gameOver) {
      await _roundEnd(gen);
      return;
    }
    if (g.phase != Phase.playing) return;
    final seat = g.turn;
    if (v.isHuman(seat)) {
      if (v.mode == GameMode.passAndPlay && v.viewSeat != seat) {
        v.hider = true;
        v.hiderSeat = seat;
        _emit();
        return;
      }
      v.trickLocked = false;
      v.selected = null;
      final hintsOn = v.mode == GameMode.tutorial || _settings.hints;
      v.hint = hintsOn ? HokmBot.suggest(g, seat).id : null;
      final timerOn = _settings.turnTimer && v.mode == GameMode.solo;
      v.turnStartMs = DateTime.now().millisecondsSinceEpoch;
      v.turnMs = timerOn ? 25000 : 0;
      if (v.mode == GameMode.tutorial) _tutorialHint();
      _emit();
      if (timerOn) {
        _turnTimer = Timer(const Duration(milliseconds: 25000), () {
          final s = state;
          if (gen != _gen || s == null || !s.humanTurn || s.paused) return;
          humanPlay(HokmBot.suggest(s.game, s.viewSeat).id);
        });
      }
      return;
    }
    // bot
    final t = ref.read(remoteProvider).tuning(v.level);
    final delay = ((t.minDelay + _rnd.nextDouble() * (t.maxDelay - t.minDelay)) * 1000 * _speed).round();
    v.moods[seat] = Mood.thinking;
    v.turnStartMs = DateTime.now().millisecondsSinceEpoch;
    v.turnMs = delay;
    _emit();
    if (!await _wait(delay, gen)) return;
    final card = _bots[seat].chooseCard(v.game, seat);
    if (v.moods[seat] == Mood.thinking) v.moods.remove(seat);
    await _play(gen, seat, card);
  }

  Future<void> _play(int gen, int seat, PlayingCard card) async {
    final v = _v;
    final before = v.game;
    final lead = before.leadSuit;
    v.game = HokmEngine.play(before, seat, card);
    v.selected = null;
    v.hint = null;
    v.turnMs = 0;
    v.trickLocked = false;
    audio.play(Sfx.place);
    if (v.isHuman(seat)) audio.lightHaptic();
    final trump = v.game.trump;
    final trick = v.game.phase == Phase.trickComplete ? v.game.trick : v.game.trick;
    final isCut = trump != null && lead != null && lead != trump && card.suit == trump &&
        trick[HokmEngine.winningIndex(trick, trump)].card == card;
    if (isCut) {
      v.fxTrumpCut++;
      v.fxCutSeat = seat;
      v.fxShake++;
      if (v.isHuman(seat)) v.humanCutsRound++;
      Future.delayed(const Duration(milliseconds: 260), () {
        audio.play(Sfx.trumpCut);
        audio.mediumHaptic();
      });
      if (!v.isHuman(seat) && _rnd.nextDouble() < 0.55) {
        _emote(seat, const ['بُریدم! ⚡', 'حکم زدم 😎', 'برق‌آسا ⚡'][_rnd.nextInt(3)], mood: Mood.happy);
      }
    }
    _emit();
    _save();
    if (!await _wait(isCut ? 650 : 430, gen)) return;
    await _scheduleTurn(gen);
  }

  Future<void> _collect(int gen) async {
    final v = _v;
    if (!await _wait((780 * _speed).round().clamp(500, 1000), gen)) return;
    final winner = HokmEngine.trickWinnerSeat(v.game.trick, v.game.trump);
    for (final t in v.game.trick) {
      v.wonBy[t.card.id] = winner;
    }
    v.stage = Stage.collecting;
    _emit();
    audio.play(Sfx.collect, volume: 0.8);
    _reactToTrick(winner);
    if (!await _wait(620, gen)) return;
    final wasFirst = v.game.trickNumber == 0;
    v.game = HokmEngine.collectTrick(v.game);
    v.stage = Stage.playing;
    _emit();
    _save();
    if (v.mode == GameMode.tutorial && wasFirst) {
      _coach('after1', 'برندهٔ هر دست، دست بعد را شروع می‌کند.\nتیمی که زودتر ۷ دست ببرد برندهٔ دور است؛ «کُت» (۷ به ۰) امتیاز بیشتری دارد!');
    }
    await _scheduleTurn(gen);
  }

  void _reactToTrick(int winner) {
    final v = _v;
    final team = teamOf(winner);
    for (var s = 0; s < 4; s++) {
      if (v.isHuman(s)) continue;
      final roll = _rnd.nextDouble();
      if (teamOf(s) == team) {
        if (s == winner && roll < 0.22) {
          _emote(s, const ['مال ما شد! 😎', 'بفرمایید 😏', 'این یکی هم ما'][_rnd.nextInt(3)], mood: Mood.happy);
        } else if (s != winner && v.isHuman(winner) && roll < 0.35) {
          _emote(s, const ['ایول یار! 👏', 'دمت گرم یار!', 'آفرین! 🔥'][_rnd.nextInt(3)], mood: Mood.happy);
        } else {
          _mood(s, Mood.happy);
        }
      } else {
        if (roll < 0.12) {
          _emote(s, const ['ای بابا! 😕', 'حیف شد...', 'جبران می‌کنیم'][_rnd.nextInt(3)], mood: Mood.sad);
        } else if (roll < 0.4) {
          _mood(s, Mood.sad);
        }
      }
    }
  }

  Future<void> _roundEnd(int gen) async {
    final v = _v;
    final r = v.game.lastResult!;
    final us = v.mode == GameMode.passAndPlay ? 0 : teamOf(0);
    final usWon = r.winnerTeam == us;
    v.selected = null;
    v.hint = null;
    if (r.kot) {
      v.fxKot++;
      v.kotForUs = usWon;
      audio.play(Sfx.kot);
      audio.heavyHaptic();
      for (var s = 0; s < 4; s++) {
        if (v.isHuman(s)) continue;
        teamOf(s) == r.winnerTeam ? _emote(s, 'کُت! 🔥', mood: Mood.happy) : _emote(s, '😩', mood: Mood.sad);
      }
      _emit();
      if (!await _wait(3400, gen)) return;
    } else {
      if (usWon || v.mode == GameMode.passAndPlay) {
        v.fxConfetti++;
        audio.play(Sfx.win);
      } else {
        audio.play(Sfx.lose);
      }
      for (var s = 0; s < 4; s++) {
        if (v.isHuman(s)) continue;
        _mood(s, teamOf(s) == r.winnerTeam ? Mood.happy : Mood.sad);
      }
      _emit();
      if (!await _wait(1500, gen)) return;
    }
    if (v.mode == GameMode.solo) {
      final prof = ref.read(profileProvider.notifier);
      v.roundReward = prof.onRoundEnd(RoundReport(
        won: usWon,
        kot: r.kot && usWon,
        kotted: r.kot && !usWon,
        hakemKot: r.hakemKot && usWon,
        wasHakem: teamOf(r.hakem) == us,
        trumpCuts: v.humanCutsRound,
      ));
      if (v.roundReward!.coins > 0) audio.play(Sfx.coin, volume: 0.7);
    }
    if (v.mode == GameMode.tutorial) {
      final st = ref.read(settingsProvider.notifier);
      st.update((s) => s.copyWith(tutorialDone: true));
      v.coach = null;
    }
    if (v.game.phase == Phase.gameOver || v.mode == GameMode.tutorial) {
      if (v.mode == GameMode.solo) {
        final won = v.game.matchWinner == us;
        final report = GameReport(
          won: won,
          vsPro: v.level == BotLevel.pro,
          ourScore: v.game.scores[us],
          theirScore: v.game.scores[1 - us],
          kots: 0,
        );
        v.gameReward = ref.read(profileProvider.notifier).onGameEnd(report);
        if (won) {
          v.fxConfetti++;
          audio.play(Sfx.win);
        }
        _submitLeaderboard(report);
      }
      v.stage = Stage.gameOver;
      Storage.delete(StoreKeys.savedGame);
    } else {
      v.stage = Stage.roundSummary;
      _save();
    }
    _emit();
  }

  void _submitLeaderboard(GameReport g) {
    final remote = ref.read(remoteProvider);
    if (!remote.feature('leaderboard')) return;
    final nick = _settings.nickname.trim().isEmpty ? 'بازیکن ${SupabaseService.deviceId().substring(0, 4)}' : _settings.nickname.trim();
    unawaited(SupabaseService.instance.submitScore(
      nickname: nick,
      points: g.won ? 10 : 2,
      wins: g.won ? 1 : 0,
      kots: g.kots,
    ));
  }

  // ============================================================== helpers
  void _emote(int seat, String text, {Mood? mood}) {
    final v = state;
    if (v == null) return;
    final key = ++_emoteKey;
    v.emotes[seat] = Emote(text, key);
    if (mood != null) v.moods[seat] = mood;
    _emit();
    Future.delayed(const Duration(milliseconds: 2200), () {
      final s = state;
      if (s == null) return;
      if (s.emotes[seat]?.key == key) {
        s.emotes.remove(seat);
        if (s.moods[seat] == mood) s.moods.remove(seat);
        _emit();
      }
    });
  }

  void _mood(int seat, Mood mood) {
    final v = state;
    if (v == null) return;
    v.moods[seat] = mood;
    final key = ++_emoteKey;
    _emit();
    Future.delayed(const Duration(milliseconds: 1600), () {
      final s = state;
      if (s == null || s.moods[seat] != mood || _emoteKey != key) return;
      s.moods.remove(seat);
      _emit();
    });
  }

  void _coach(String id, String text) {
    final v = _v;
    if (v.coachSeen.contains(id)) return;
    v.coachSeen.add(id);
    v.coach = text;
    v.coachKey++;
  }

  void _tutorialHint() {
    final v = _v;
    final g = v.game;
    final lead = g.leadSuit;
    final hand = g.hands[v.viewSeat];
    if (lead == null) {
      _coach('lead', 'نوبت شماست! یک کارت را لمس کنید تا بالا بیاید، دوباره لمس کنید یا آن را به وسط میز بکشید.\nکارت پیشنهادی می‌درخشد ✨');
      return;
    }
    final hasLead = hand.any((c) => c.suit == lead);
    if (hasLead) {
      final w = g.trick[HokmEngine.winningIndex(g.trick, g.trump)];
      if (teamOf(w.seat) == teamOf(v.viewSeat)) {
        _coach('partner', 'یارتان فعلاً این دست را می‌برد؛ کارت کوچک بیندازید تا کارت‌های بزرگ هدر نرود 🤝');
      } else {
        _coach('follow', 'باید از خال زمین (${lead.faName}) بازی کنید؛ کارت‌های غیرمجاز کم‌رنگ شده‌اند.');
      }
    } else if (g.trump != null && hand.any((c) => c.suit == g.trump)) {
      _coach('cut', 'از خال ${lead.faName} ندارید! می‌توانید با «حکم» (${g.trump!.faName}) ببُرید ⚡ یا یک کارت بی‌ارزش بیندازید.');
    }
  }
}

final gameProvider = NotifierProvider<GameController, TableView?>(GameController.new);
