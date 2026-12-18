import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/remote_content.dart';
import '../../core/persian.dart';
import '../../core/theme.dart';
import '../../engine/ai.dart';
import '../../engine/cards.dart';
import '../../engine/game_state.dart';
import '../../game/game_controller.dart';
import '../../game/table_view.dart';
import '../../monetization/ad_service.dart';
import '../../monetization/house_ad_widgets.dart';
import '../../services/audio.dart';
import '../../services/perf.dart';
import '../../services/profile.dart';
import '../../services/settings.dart';
import '../effects/effects.dart';
import '../widgets/animated_card.dart';
import '../widgets/avatar.dart';
import '../widgets/card_painter.dart';
import '../widgets/lux.dart';
import '../widgets/table_painter.dart';
import 'table_layout.dart';
import 'top_bar.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});
  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  int? _dragId;
  Offset _drag = Offset.zero;
  final Map<int, Widget> _faces = {};
  bool _menu = false;
  bool _lastTrick = false;
  Timer? _ringTicker;

  GameController get _ctrl => ref.read(gameProvider.notifier);

  Widget _face(int id) => _faces.putIfAbsent(
        id,
        () => RepaintBoundary(child: CustomPaint(painter: CardFacePainter(PlayingCard.fromId(id)))),
      );

  @override
  void initState() {
    super.initState();
    // keeps the turn ring smooth even when no state changes happen
    _ringTicker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted && (ref.read(gameProvider)?.turnMs ?? 0) > 0) setState(() {});
    });
  }

  @override
  void dispose() {
    _ringTicker?.cancel();
    super.dispose();
  }

  void _exit() {
    _ctrl.leave();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(gameProvider);
    final settings = ref.watch(settingsProvider);
    final remote = ref.watch(remoteProvider);
    final lite = ref.watch(reducedFxProvider);
    if (v == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: AppColors.gold)));
    }
    final theme = remote.themeById(settings.tableTheme);
    final backDef = remote.backById(settings.cardBack);
    final back = RepaintBoundary(child: CustomPaint(painter: CardBackPainter(backDef)));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) setState(() => _menu = !_menu);
        _ctrl.setPaused(_menu);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(builder: (context, cons) {
          final L = TableLayout(cons.biggest);
          final specs = computeCardSpecs(v, L, dragging: _dragId);
          final g = v.game;
          final cutPos = v.fxCutSeat >= 0 ? L.trickPos(v.pos(v.fxCutSeat)) : L.center;
          final aceSeat = g.hakem >= 0 ? v.pos(g.hakem) : 0;
          return Stack(children: [
            ShakeFx(
              trigger: lite ? 0 : v.fxShake,
              child: Stack(children: [
                Positioned.fill(child: Transform.scale(scale: 1.04, child: TableBackground(theme: theme, lite: lite))),
                Positioned.fill(child: AceGlowFx(trigger: v.fxAce, at: L.drawSpot(aceSeat, 1))),
                // avatars (under the cards in flight)
                for (var seat = 0; seat < 4; seat++) _avatar(v, L, seat, lite),
                // cards
                for (final s in specs)
                  AnimatedCard(
                    key: ValueKey(s.id),
                    pose: s.pose,
                    motion: lite ? CardMotion(durationMs: (s.motion.durationMs * 0.8).round(), delayMs: s.motion.delayMs, arc: s.motion.arc, curve: s.motion.curve) : s.motion,
                    size: L.cardSize,
                    face: _face(s.id),
                    back: back,
                    glow: s.glow,
                    selected: s.selected,
                    dim: s.dim,
                    lite: lite,
                    drag: _dragId == s.id ? _drag : Offset.zero,
                    onTap: s.interactive ? () => _ctrl.humanSelect(s.id) : null,
                    onPanStart: s.interactive ? (_) => setState(() {
                          _dragId = s.id;
                          _drag = Offset.zero;
                        }) : null,
                    onPanUpdate: s.interactive ? (d) => setState(() => _drag += d.delta) : null,
                    onPanEnd: s.interactive
                        ? (d) {
                            final play = _drag.dy < -L.handH * 0.35 || d.velocity.pixelsPerSecond.dy < -700;
                            final id = s.id;
                            setState(() {
                              _dragId = null;
                              _drag = Offset.zero;
                            });
                            if (play) _ctrl.humanPlay(id);
                          }
                        : null,
                  ),
              ]),
            ),
            Positioned.fill(child: ShuffleFx(trigger: v.fxShuffle, center: L.center, cardSize: L.cardSize * TableLayout.deckScale, back: back)),
            Positioned.fill(child: LightningFx(trigger: v.fxTrumpCut, target: cutPos, lite: lite)),
            Positioned.fill(
              child: TrumpRevealFx(trigger: v.fxTrumpReveal, suit: g.trump, center: L.center, target: Offset(L.w - 31, 27)),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: TopBar(
                v: v,
                soundOn: settings.sound,
                onMenu: () {
                  setState(() => _menu = true);
                  _ctrl.setPaused(true);
                },
                onLastTrick: () => setState(() => _lastTrick = true),
                onSound: () {
                  ref.read(settingsProvider.notifier).update((s) => s.copyWith(sound: !s.sound, music: !s.sound));
                  final on = ref.read(settingsProvider).sound;
                  audio.soundOn = on;
                  audio.setMusic(on);
                },
              ).animate().slideY(begin: -1, end: 0, duration: 500.ms, curve: Curves.easeOutCubic),
            ),
            _statusLabel(v, L),
            _trumpChooser(v, L),
            Positioned.fill(child: ConfettiFx(trigger: v.fxConfetti, count: lite ? 50 : 160)),
            Positioned.fill(child: KotFx(trigger: v.fxKot, forUs: v.kotForUs, lite: lite)),
            _coach(v),
            _summaryOverlay(v),
            if (_lastTrick) _lastTrickOverlay(v),
            if (v.hider) _hider(v),
            if (_menu) _menuOverlay(settings),
          ]);
        }),
      ),
    );
  }

  // ----------------------------------------------------------------- avatars
  Widget _avatar(TableView v, TableLayout L, int seat, bool lite) {
    final p = v.pos(seat);
    final c = L.avatarPos(p);
    final g = v.game;
    final isTurn = (v.stage == Stage.playing && g.phase == Phase.playing && g.turn == seat) ||
        (v.stage == Stage.trumpChoice && g.hakem == seat);
    final hakemVisible = g.hakem == seat && (v.stage != Stage.hakemDraw || v.drawShown >= g.hakemDraw.length);
    final bubble = switch (p) { 0 => Alignment.topCenter, 1 => Alignment.centerLeft, 2 => Alignment.bottomCenter, _ => Alignment.centerRight };
    final size = L.avatar;
    return Positioned(
      left: c.dx - (size + 40) / 2,
      top: c.dy - (size + 46) / 2,
      child: SeatAvatar(
        seat: seat,
        name: seatName(v, seat),
        isHakem: hakemVisible,
        mood: v.moods[seat] ?? Mood.neutral,
        emote: v.emotes[seat],
        isTurn: isTurn,
        turnStartMs: v.turnStartMs,
        turnMs: g.turn == seat ? v.turnMs : 0,
        human: v.isHuman(seat),
        size: size,
        tricks: g.phase == Phase.selectingHakem ? 0 : g.tricksBySeat[seat],
        lite: lite,
        bubbleDir: bubble,
      ).animate().fadeIn(duration: 500.ms, delay: (seat * 90).ms).scale(begin: const Offset(0.7, 0.7), curve: Curves.easeOutBack),
    );
  }

  // ----------------------------------------------------------------- status
  Widget _statusLabel(TableView v, TableLayout L) {
    String? text;
    final g = v.game;
    if (v.stage == Stage.hakemDraw) {
      text = 'تعیین حاکم: اولین آس...';
    } else if (v.stage == Stage.trumpChoice && !v.isHuman(g.hakem)) {
      text = '${seatName(v, g.hakem)} در حال انتخاب حکم...';
    } else if (v.humanTurn && v.game.trick.isEmpty && v.selected == null) {
      text = 'نوبت شما — کارت را لمس کنید یا به وسط بکشید';
    }
    return Positioned(
      left: 0,
      right: 0,
      top: L.center.dy + L.handH * 0.62,
      child: IgnorePointer(
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: text == null
                ? const SizedBox(key: ValueKey('none'))
                : Container(
                    key: ValueKey(text),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(14)),
                    child: Text(text, style: const TextStyle(fontSize: 13, color: AppColors.goldLight, fontWeight: FontWeight.w700)),
                  ),
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- trump chooser
  Widget _trumpChooser(TableView v, TableLayout L) {
    final g = v.game;
    final show = v.stage == Stage.trumpChoice && v.isHuman(g.hakem) && !v.hider && g.phase == Phase.choosingTrump && g.hakem == v.viewSeat;
    final suggestion = show ? HokmBot.chooseTrump(g.hands[g.hakem]) : null;
    return Positioned(
      left: 0,
      right: 0,
      top: L.center.dy - 80,
      child: IgnorePointer(
        ignoring: !show,
        child: AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 350),
          child: AnimatedSlide(
            offset: show ? Offset.zero : const Offset(0, 0.3),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutBack,
            child: Center(
              child: GoldFrame(
                width: 400,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('شما حاکم هستید! خال حکم را انتخاب کنید', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: AppColors.goldLight)),
                  const SizedBox(height: 12),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    for (final s in Suit.values)
                      _SuitButton(
                        suit: s,
                        recommended: (ref.read(settingsProvider).hints || v.mode == GameMode.tutorial) && s == suggestion,
                        count: g.hands[g.hakem].where((c) => c.suit == s).length,
                        onTap: () => _ctrl.chooseTrump(s),
                      ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- coach
  Widget _coach(TableView v) {
    final text = v.coach;
    return Positioned(
      top: 62,
      left: 0,
      right: 0,
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (c, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(position: Tween(begin: const Offset(0, -0.3), end: Offset.zero).animate(a), child: c),
          ),
          child: text == null
              ? const SizedBox(key: ValueKey('nocoach'))
              : GoldFrame(
                  key: ValueKey(v.coachKey),
                  width: 520,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  child: Row(children: [
                    const Text('🎓', style: TextStyle(fontSize: 26)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5, height: 1.6))),
                    const SizedBox(width: 8),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      GoldButton(label: 'فهمیدم', small: true, onTap: _ctrl.dismissCoach),
                      if (v.mode == GameMode.tutorial)
                        TextButton(
                          onPressed: () {
                            ref.read(settingsProvider.notifier).update((s) => s.copyWith(tutorialDone: true));
                            _exit();
                          },
                          child: const Text('رد آموزش', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                        ),
                    ]),
                  ]),
                ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- round / game summary
  Widget _summaryOverlay(TableView v) {
    final show = v.stage == Stage.roundSummary || v.stage == Stage.gameOver;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !show,
        child: AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 450),
          child: Container(
            color: Colors.black.withValues(alpha: 0.6),
            child: show ? Center(child: _SummaryPanel(v: v, onNext: _onNextRound, onExit: _exit, onReplay: _replay)) : null,
          ),
        ),
      ),
    );
  }

  Future<void> _onNextRound() async {
    // ads ONLY here: between rounds, never mid-hand
    await maybeShowBetweenRoundsAd(context, ref);
    if (!mounted) return;
    _ctrl.nextRound();
  }

  void _replay() {
    final v = ref.read(gameProvider);
    _ctrl.startNew(mode: v?.mode == GameMode.tutorial ? GameMode.solo : (v?.mode ?? GameMode.solo), level: v?.level);
  }

  Widget _lastTrickOverlay(TableView v) => Positioned.fill(
        child: GestureDetector(
          onTap: () => setState(() => _lastTrick = false),
          child: Container(
            color: Colors.black.withValues(alpha: 0.55),
            child: Center(child: GoldFrame(width: 360, child: LastTrickView(v: v))),
          ).animate().fadeIn(duration: 250.ms),
        ),
      );

  Widget _hider(TableView v) => Positioned.fill(
        child: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(colors: [AppColors.emeraldLight, AppColors.emeraldDeep], radius: 1.1),
          ),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.swap_horiz_rounded, size: 64, color: AppColors.goldLight)
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .moveX(begin: -10, end: 10, duration: 900.ms),
              const SizedBox(height: 10),
              Text('گوشی را به «${seatName(v, v.hiderSeat)}» بدهید', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              const Text('بازیکن دیگر نباید کارت‌ها را ببیند 🙈', style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 22),
              GoldButton(label: 'آماده‌ام، نشان بده', icon: Icons.visibility_rounded, onTap: _ctrl.revealHider),
            ]),
          ),
        ).animate().fadeIn(duration: 300.ms),
      );

  Widget _menuOverlay(Settings s) => Positioned.fill(
        child: Container(
          color: Colors.black.withValues(alpha: 0.65),
          child: Center(
            child: GoldFrame(
              width: 340,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('توقف بازی', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
                const SizedBox(height: 10),
                SwitchListTile(
                  dense: true,
                  title: const Text('صدا'),
                  value: s.sound,
                  onChanged: (x) {
                    ref.read(settingsProvider.notifier).update((st) => st.copyWith(sound: x));
                    audio.soundOn = x;
                  },
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('موسیقی'),
                  value: s.music,
                  onChanged: (x) {
                    ref.read(settingsProvider.notifier).update((st) => st.copyWith(music: x));
                    audio.setMusic(x);
                  },
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('راهنما (کارت پیشنهادی)'),
                  value: s.hints,
                  onChanged: (x) => ref.read(settingsProvider.notifier).update((st) => st.copyWith(hints: x)),
                ),
                const SizedBox(height: 10),
                GoldButton(
                  label: 'ادامهٔ بازی',
                  icon: Icons.play_arrow_rounded,
                  onTap: () {
                    setState(() => _menu = false);
                    _ctrl.setPaused(false);
                  },
                ),
                const SizedBox(height: 10),
                GoldButton(label: 'خروج (ذخیره می‌شود)', outlined: true, icon: Icons.home_rounded, onTap: () {
                  _ctrl.setPaused(false);
                  _exit();
                }),
              ]),
            ),
          ),
        ).animate().fadeIn(duration: 250.ms),
      );
}

class _SuitButton extends StatefulWidget {
  final Suit suit;
  final bool recommended;
  final int count;
  final VoidCallback onTap;
  const _SuitButton({required this.suit, required this.recommended, required this.count, required this.onTap});
  @override
  State<_SuitButton> createState() => _SuitButtonState();
}

class _SuitButtonState extends State<_SuitButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    Widget b = GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        audio.play(Sfx.click);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.9 : 1,
        duration: const Duration(milliseconds: 120),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 66,
            height: 66,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(colors: [Color(0xFFFFFDF4), Color(0xFFE9D6A0)]),
              border: Border.all(color: widget.recommended ? AppColors.goldLight : AppColors.goldDark, width: widget.recommended ? 3 : 1.5),
              boxShadow: [
                BoxShadow(color: widget.recommended ? AppColors.goldLight.withValues(alpha: 0.8) : Colors.black54, blurRadius: widget.recommended ? 18 : 6),
              ],
            ),
            child: SuitIcon(widget.suit, size: 38),
          ),
          const SizedBox(height: 4),
          Text('${widget.suit.faName} (${fa(widget.count)})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
    if (widget.recommended) {
      b = b.animate(onPlay: (c) => c.repeat(reverse: true)).scale(begin: const Offset(1, 1), end: const Offset(1.06, 1.06), duration: 800.ms);
    }
    return b;
  }
}

class _SummaryPanel extends ConsumerStatefulWidget {
  final TableView v;
  final Future<void> Function() onNext;
  final VoidCallback onExit;
  final VoidCallback onReplay;
  const _SummaryPanel({required this.v, required this.onNext, required this.onExit, required this.onReplay});
  @override
  ConsumerState<_SummaryPanel> createState() => _SummaryPanelState();
}

class _SummaryPanelState extends ConsumerState<_SummaryPanel> {
  bool _busy = false;
  bool _doubled = false;
  dynamic _ad;

  @override
  void initState() {
    super.initState();
    final noAds = ref.read(profileProvider).noAds;
    if (!noAds && widget.v.mode == GameMode.solo) {
      final svc = HouseAdService(ref.read);
      _ad = null;
      try {
        _ad = svc.pick('banner');
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.v;
    final g = v.game;
    final r = g.lastResult;
    final over = v.stage == Stage.gameOver;
    const us = 0;
    final usWon = r != null && r.winnerTeam == us;
    final matchWon = g.matchWinner == us;
    final tut = v.mode == GameMode.tutorial;
    String title;
    if (tut) {
      title = 'آموزش تمام شد! 🎓';
    } else if (over) {
      title = v.mode == GameMode.passAndPlay ? (matchWon ? 'بازیکن ۱ برنده شد! 🏆' : 'بازیکن ۲ برنده شد! 🏆') : (matchWon ? 'پیروز شدید! 🏆' : 'این بار نشد...');
    } else if (r?.kot == true) {
      title = usWon ? 'کُت زدید! 💥' : 'کُت شدید 😩';
    } else {
      title = v.mode == GameMode.passAndPlay ? 'دور ${fa(r?.roundNumber ?? 0)} تمام شد' : (usWon ? 'این دور مال شما!' : 'این دور را باختید');
    }
    final reward = over ? v.gameReward : v.roundReward;
    final remote = ref.watch(remoteProvider);
    return GoldFrame(
      width: 460,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.goldLight))
            .animate()
            .scale(begin: const Offset(0.5, 0.5), duration: 600.ms, curve: Curves.elasticOut),
        const SizedBox(height: 10),
        if (r != null)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _stat('دست‌های ما', fa(r.tricks[0]), AppColors.turquoise),
            const SizedBox(width: 20),
            _stat('دست‌های حریف', fa(r.tricks[1]), AppColors.ruby),
            const SizedBox(width: 20),
            _stat('امتیاز این دور', '+${fa(r.points)}', AppColors.goldLight),
          ]),
        const SizedBox(height: 10),
        Text('امتیاز کل:  ما ${fa(g.scores[0])}  —  ${fa(g.scores[1])} حریف', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        if (r != null && !over && !tut) ...[
          const SizedBox(height: 4),
          Text(
            r.winnerTeam == (r.hakem % 2) ? 'حاکم بعدی: ${seatName(v, r.hakem)} (بدون تغییر)' : 'حاکمی به ${seatName(v, (r.hakem + 1) % 4)} رسید 👑',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ],
        if (reward != null && (reward.coins > 0 || reward.xp > 0)) ...[
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('🪙 +${fa(reward.coins * (_doubled ? 2 : 1))}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
            const SizedBox(width: 18),
            Text('✨ +${fa(reward.xp)} تجربه', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ]).animate().fadeIn(delay: 300.ms).slideY(begin: 0.4, end: 0),
        ],
        if (reward != null && reward.challengeDone)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('🎯 چالش روزانه انجام شد! جایزه واریز شد', style: TextStyle(color: AppColors.turquoise, fontWeight: FontWeight.w700)),
          ).animate().shimmer(duration: 1500.ms),
        if (reward != null && reward.levelUp)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('⬆️ سطح شما بالا رفت!', style: TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.w800)),
          ).animate().scale(curve: Curves.elasticOut, duration: 800.ms),
        if (reward != null)
          for (final a in reward.newAchievements)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${a.icon} دستاورد جدید: ${a.title} (+${fa(a.reward)} سکه)', style: const TextStyle(fontWeight: FontWeight.w700)),
            ).animate().fadeIn(delay: 500.ms),
        if (_ad != null && !over) ...[
          const SizedBox(height: 12),
          Transform.scale(scale: 0.9, child: HouseAdCard(ad: _ad)).animate().fadeIn(delay: 400.ms),
        ],
        const SizedBox(height: 14),
        if (!over && !tut)
          GoldButton(
            label: 'دور بعد',
            icon: Icons.arrow_back_rounded,
            onTap: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    await widget.onNext();
                    if (mounted) setState(() => _busy = false);
                  },
          )
        else
          Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
            GoldButton(label: tut ? 'شروع بازی واقعی' : 'بازی دوباره', icon: Icons.replay_rounded, onTap: widget.onReplay),
            GoldButton(label: 'خانه', outlined: true, icon: Icons.home_rounded, onTap: widget.onExit),
            if (over && !tut && v.mode == GameMode.solo && remote.feature('rewarded_ads') && !_doubled && (reward?.coins ?? 0) > 0)
              GoldButton(
                label: 'سکه ×۲ با تبلیغ',
                small: true,
                outlined: true,
                icon: Icons.play_circle_outline_rounded,
                onTap: () async {
                  final ok = await ref.read(adServiceProvider).showRewarded(context);
                  if (ok && mounted) {
                    ref.read(profileProvider.notifier).addCoins(reward!.coins);
                    audio.play(Sfx.coin);
                    setState(() => _doubled = true);
                  }
                },
              ),
          ]),
      ]),
    );
  }

  Widget _stat(String label, String value, Color color) => Column(children: [
        Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: color)),
        Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
      ]);
}
