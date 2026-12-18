import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/backend_config.dart';
import '../../backend/remote_content.dart';
import '../../core/nav.dart';
import '../../core/persian.dart';
import '../../core/theme.dart';
import '../../engine/ai.dart';
import '../../engine/cards.dart';
import '../../game/game_controller.dart';
import '../../game/table_view.dart';
import '../../monetization/ad_service.dart';
import '../../monetization/house_ad_widgets.dart';
import '../../services/audio.dart';
import '../../services/perf.dart';
import '../../services/profile.dart';
import '../../services/settings.dart';
import '../game/game_screen.dart';
import '../widgets/card_painter.dart';
import '../widgets/lux.dart';
import '../widgets/table_painter.dart';
import 'leaderboard_screen.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _hasSave = false;
  static bool _sessionChecksDone = false;

  @override
  void initState() {
    super.initState();
    _hasSave = GameController.hasSavedGame();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sessionChecks());
  }

  Future<void> _sessionChecks() async {
    if (_sessionChecksDone) return;
    _sessionChecksDone = true;
    await ref.read(remoteProvider.notifier).refresh();
    if (!mounted) return;
    final remote = ref.read(remoteProvider);
    // 1. forced / optional update
    final minV = remote.cfg<int>('min_version_code', 0);
    final latest = remote.cfg<int>('latest_version_code', kAppVersionCode);
    if (minV > kAppVersionCode || latest > kAppVersionCode) {
      await _updateDialog(force: minV > kAppVersionCode);
      if (!mounted) return;
    }
    // 2. daily login reward
    final prof = ref.read(profileProvider.notifier);
    if (prof.canClaimDaily) {
      final coins = prof.claimDailyLogin();
      if (coins != null && mounted) await _dailyDialog(coins);
    }
    if (!mounted) return;
    // 3. house popup (server scheduled)
    if (!ref.read(profileProvider).noAds) {
      final ad = HouseAdService(ref.read).pick('popup');
      if (ad != null) {
        ref.read(profileProvider.notifier).countAdView(ad.id);
        await showHouseAdDialog(context, ad);
      }
    }
  }

  Future<void> _updateDialog({required bool force}) {
    final remote = ref.read(remoteProvider);
    final msg = force ? remote.cfg<String>('force_update_message', '') : remote.cfg<String>('update_message', '');
    final url = remote.cfg<String>('apk_url', '');
    final store = remote.cfg<String>('store_url', kMyketWebUrl);
    return showLuxDialog(
      context,
      GoldFrame(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.system_update_rounded, size: 46, color: AppColors.goldLight).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: -4, end: 4),
          const SizedBox(height: 8),
          Text(force ? 'به‌روزرسانی ضروری' : 'نسخهٔ جدید آماده است', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
          const SizedBox(height: 8),
          Text(msg, textAlign: TextAlign.center, style: const TextStyle(height: 1.7)),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
            GoldButton(label: 'دریافت از مایکت', icon: Icons.shop_rounded, onTap: () => openLink(store)),
            if (url.isNotEmpty) GoldButton(label: 'دانلود مستقیم', outlined: true, icon: Icons.download_rounded, onTap: () => openLink(url)),
            if (!force) TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('بعداً', style: TextStyle(color: AppColors.muted))),
          ]),
        ]),
      ),
      dismissible: !force,
    );
  }

  Future<void> _dailyDialog(int coins) {
    final p = ref.read(profileProvider);
    audio.play(Sfx.coin);
    return showLuxDialog(
      context,
      GoldFrame(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🎁', style: TextStyle(fontSize: 56)).animate().scale(curve: Curves.elasticOut, duration: 900.ms).then().shake(),
          const Text('جایزهٔ ورود روزانه', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
          const SizedBox(height: 6),
          Text('روز ${fa(p.loginStreak)} پیاپی', style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 10),
          Text('🪙 +${faNum(coins)}', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: AppColors.goldLight))
              .animate()
              .fadeIn(delay: 300.ms)
              .scale(begin: const Offset(0.5, 0.5), curve: Curves.easeOutBack),
          const SizedBox(height: 14),
          GoldButton(label: 'دریافت', onTap: () => Navigator.of(context).pop()),
        ]),
      ),
    );
  }

  void _start(GameMode mode, {BotLevel? level, int? target}) {
    audio.play(Sfx.click);
    ref.read(gameProvider.notifier).startNew(mode: mode, level: level, target: target);
    _goGame();
  }

  void _resume() {
    audio.play(Sfx.click);
    if (ref.read(gameProvider.notifier).resume()) _goGame();
  }

  Future<void> _goGame() async {
    await Navigator.of(context).push(LuxRoute(const GameScreen()));
    if (mounted) setState(() => _hasSave = GameController.hasSavedGame());
  }

  void _quickStart() {
    final s = ref.read(settingsProvider);
    if (!s.tutorialDone) {
      _askTutorial();
      return;
    }
    _start(GameMode.solo);
  }

  Future<void> _askTutorial() async {
    final r = await showLuxDialog<bool>(
      context,
      GoldFrame(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🎓', style: TextStyle(fontSize: 44)),
          const Text('اولین بار است؟', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
          const SizedBox(height: 6),
          const Text('یک دست آموزشی تعاملی (کمتر از ۳ دقیقه) قوانین حکم را یاد می‌دهد.', textAlign: TextAlign.center, style: TextStyle(height: 1.6)),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            GoldButton(label: 'آموزش', icon: Icons.school_rounded, onTap: () => Navigator.of(context).pop(true)),
            const SizedBox(width: 10),
            GoldButton(label: 'رد کن، بازی!', outlined: true, onTap: () => Navigator.of(context).pop(false)),
          ]),
        ]),
      ),
    );
    if (!mounted) return;
    if (r == true) {
      _start(GameMode.tutorial);
    } else if (r == false) {
      ref.read(settingsProvider.notifier).update((s) => s.copyWith(tutorialDone: true));
      _start(GameMode.solo);
    }
  }

  Future<void> _newGameSheet({bool pass = false}) async {
    final s = ref.read(settingsProvider);
    var level = s.level;
    var target = s.targetScore;
    final r = await showLuxDialog<bool>(
      context,
      StatefulBuilder(builder: (context, setSt) {
        return GoldFrame(
          width: 440,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(pass ? 'بازی دو نفره روی یک گوشی' : 'بازی جدید', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
            if (pass)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('بازیکن ۱ و ۲ حریف هم هستند و هرکدام یک یار رباتی دارند.', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ),
            const SizedBox(height: 14),
            const Text('سطح ربات‌ها', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            _Segmented<BotLevel>(
              values: BotLevel.values,
              value: level,
              label: (l) => l.faName,
              onChanged: (l) => setSt(() => level = l),
            ),
            const SizedBox(height: 14),
            const Text('امتیاز پایان بازی', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            _Segmented<int>(values: const [3, 5, 7], value: target, label: (t) => fa(t), onChanged: (t) => setSt(() => target = t)),
            const SizedBox(height: 18),
            GoldButton(label: 'شروع', icon: Icons.play_arrow_rounded, onTap: () => Navigator.of(context).pop(true)),
          ]),
        );
      }),
    );
    if (r == true && mounted) {
      ref.read(settingsProvider.notifier).update((st) => st.copyWith(level: level, targetScore: target));
      _start(pass ? GameMode.passAndPlay : GameMode.solo, level: level, target: target);
    }
  }

  void _push(Widget w) {
    audio.play(Sfx.click);
    Navigator.of(context).push(LuxRoute(w)).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final remote = ref.watch(remoteProvider);
    final profile = ref.watch(profileProvider);
    final settings = ref.watch(settingsProvider);
    final lite = ref.watch(reducedFxProvider);
    final event = remote.activeEvent();
    final ann = remote.announcement;
    final theme = remote.themeById(settings.tableTheme);
    final back = remote.backById(settings.cardBack);
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(child: TableBackground(theme: theme, lite: lite)),
        Positioned.fill(child: Container(color: Colors.black.withValues(alpha: 0.35))),
        // decorative floating cards
        Positioned(left: 24, bottom: -30, child: _floatCard(const PlayingCard(Suit.spades, 14), back, -0.25, 0)),
        Positioned(left: 96, bottom: -48, child: _floatCard(const PlayingCard(Suit.hearts, 13), back, 0.05, 1)),
        Positioned(right: 30, bottom: -40, child: _floatCard(null, back, 0.2, 2)),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Column(children: [
              // header
              Row(children: [
                _ProfileChip(profile: profile, nickname: settings.nickname),
                const Spacer(),
                _CoinChip(coins: profile.coins, onTap: () => _push(const ShopScreen())),
                const SizedBox(width: 8),
                _RoundIcon(icon: Icons.settings_rounded, onTap: () => _push(const SettingsScreen())),
              ]).animate().fadeIn(duration: 500.ms).slideY(begin: -0.4, end: 0),
              if (ann != null || event != null) const SizedBox(height: 8),
              if (event != null) _EventBanner(title: event.title, subtitle: event.subtitle, color: event.color, onTap: () => _push(const ShopScreen())),
              if (ann != null && event == null) _AnnouncementBar(text: ann.text, color: ann.color, link: ann.link),
              Expanded(
                child: Row(children: [
                  // main column
                  Expanded(
                    flex: 5,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      ShaderMask(
                        shaderCallback: (r) => AppColors.goldGradient.createShader(r),
                        child: const Text('حکم', style: TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1)),
                      ).animate(onPlay: (c) => c.repeat(period: 4.seconds)).shimmer(duration: 1800.ms, color: Colors.white70),
                      const SizedBox(height: 10),
                      _BigPlayButton(onTap: _quickStart).animate().scale(delay: 200.ms, duration: 600.ms, curve: Curves.elasticOut),
                      const SizedBox(height: 12),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        child: _hasSave
                            ? GoldButton(key: const ValueKey('resume'), label: 'ادامهٔ بازی قبلی', icon: Icons.restore_rounded, outlined: true, onTap: _resume)
                            : const SizedBox(key: ValueKey('nores'), height: 50),
                      ),
                      const SizedBox(height: 6),
                      Text('سطح ربات: ${settings.level.faName} • تا ${fa(settings.targetScore)} امتیاز',
                          style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                  // menu grid
                  Expanded(
                    flex: 4,
                    child: Center(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          _MenuTile(icon: Icons.add_circle_outline_rounded, label: 'بازی جدید', onTap: () => _newGameSheet()),
                          if (remote.feature('pass_and_play'))
                            _MenuTile(icon: Icons.people_alt_rounded, label: 'دو نفره', onTap: () => _newGameSheet(pass: true)),
                          _MenuTile(icon: Icons.school_rounded, label: 'آموزش', onTap: () => _start(GameMode.tutorial)),
                          if (remote.feature('daily_challenge'))
                            _MenuTile(icon: Icons.flag_rounded, label: 'چالش روزانه', onTap: () => _push(const StatsScreen(initialTab: 1)), badge: _challengeBadge()),
                          if (remote.feature('shop')) _MenuTile(icon: Icons.storefront_rounded, label: 'فروشگاه', onTap: () => _push(const ShopScreen())),
                          _MenuTile(icon: Icons.emoji_events_rounded, label: 'آمار و دستاورد', onTap: () => _push(const StatsScreen())),
                          if (remote.feature('leaderboard'))
                            _MenuTile(icon: Icons.leaderboard_rounded, label: 'جدول هفتگی', onTap: () => _push(const LeaderboardScreen())),
                        ]
                            .asMap()
                            .entries
                            .map((e) => e.value.animate().fadeIn(delay: (120 + e.key * 70).ms, duration: 400.ms).slideX(begin: -0.2, end: 0))
                            .toList(),
                      ),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  String? _challengeBadge() {
    final prof = ref.read(profileProvider.notifier);
    final c = prof.todayChallenge();
    if (c == null) return null;
    final p = prof.challengeProgressFor(c);
    return p >= c.target ? '✓' : '${fa(p)}/${fa(c.target)}';
  }

  Widget _floatCard(PlayingCard? c, back, double angle, int i) => Transform.rotate(
        angle: angle,
        child: CardView(card: c, back: back, width: 84),
      ).animate(onPlay: (ctl) => ctl.repeat(reverse: true)).moveY(begin: 0, end: -10, duration: (2200 + i * 400).ms, curve: Curves.easeInOut);
}

class _BigPlayButton extends StatelessWidget {
  final VoidCallback onTap;
  const _BigPlayButton({required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 280,
        height: 74,
        decoration: BoxDecoration(
          gradient: AppColors.goldGradient,
          borderRadius: BorderRadius.circular(40),
          boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.55), blurRadius: 30, spreadRadius: 1)],
        ),
        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.play_arrow_rounded, size: 40, color: AppColors.emeraldDeep),
          SizedBox(width: 6),
          Text('شروع سریع', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.emeraldDeep)),
        ]),
      ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(begin: const Offset(1, 1), end: const Offset(1.035, 1.035), duration: 1100.ms, curve: Curves.easeInOut),
    );
  }
}

class _MenuTile extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? badge;
  const _MenuTile({required this.icon, required this.label, required this.onTap, this.badge});
  @override
  State<_MenuTile> createState() => _MenuTileState();
}

class _MenuTileState extends State<_MenuTile> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.93 : 1,
        duration: const Duration(milliseconds: 120),
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 118,
            height: 82,
            decoration: BoxDecoration(
              gradient: AppColors.panelGradient,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 5))],
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(widget.icon, color: AppColors.goldLight, size: 30),
              const SizedBox(height: 4),
              Text(widget.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ]),
          ),
          if (widget.badge != null)
            PositionedDirectional(
              top: -6,
              end: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: AppColors.ruby, borderRadius: BorderRadius.circular(10)),
                child: Text(widget.badge!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
              ),
            ),
        ]),
      ),
    );
  }
}

class _ProfileChip extends StatelessWidget {
  final Profile profile;
  final String nickname;
  const _ProfileChip({required this.profile, required this.nickname});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 40,
          height: 40,
          child: Stack(alignment: Alignment.center, children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: profile.levelProgress),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => CircularProgressIndicator(value: v, strokeWidth: 3.5, color: AppColors.gold, backgroundColor: Colors.white12),
            ),
            Text(fa(profile.level), style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.goldLight)),
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(nickname.isEmpty ? 'بازیکن' : nickname, style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('سطح ${fa(profile.level)} • ${fa(profile.stats.wins)} برد', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
        ]),
        const SizedBox(width: 8),
      ]),
    );
  }
}

class _CoinChip extends StatelessWidget {
  final int coins;
  final VoidCallback onTap;
  const _CoinChip({required this.coins, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          child: Row(children: [
            const Text('🪙', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(end: coins.toDouble()),
              duration: const Duration(milliseconds: 900),
              builder: (_, v, __) => Text(faNum(v.round()), style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.goldLight, fontSize: 16)),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.add_circle_rounded, size: 20, color: AppColors.gold),
          ]),
        ),
      );
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundIcon({required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) => InkResponse(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.45),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          child: Icon(icon, color: AppColors.goldLight),
        ),
      );
}

class _EventBanner extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  const _EventBanner({required this.title, required this.subtitle, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.5)!]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.goldLight, width: 1.2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(width: 10),
            Text(subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.cream)),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_left_rounded, color: AppColors.goldLight),
          ]),
        ).animate(onPlay: (c) => c.repeat(period: 5.seconds)).shimmer(duration: 1500.ms, color: Colors.white38),
      );
}

class _AnnouncementBar extends StatelessWidget {
  final String text;
  final Color color;
  final String? link;
  const _AnnouncementBar({required this.text, required this.color, this.link});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => openLink(link),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.campaign_rounded, size: 18, color: AppColors.cream),
            const SizedBox(width: 8),
            Flexible(child: Text(text, style: const TextStyle(fontSize: 12.5), overflow: TextOverflow.ellipsis)),
          ]),
        ).animate().fadeIn(duration: 600.ms).slideY(begin: -0.5, end: 0),
      );
}

class _Segmented<T> extends StatelessWidget {
  final List<T> values;
  final T value;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  const _Segmented({required this.values, required this.value, required this.label, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(16)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final v in values)
            GestureDetector(
              onTap: () {
                audio.play(Sfx.click);
                onChanged(v);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                  gradient: v == value ? AppColors.goldGradient : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(label(v),
                    style: TextStyle(fontWeight: FontWeight.w800, color: v == value ? AppColors.emeraldDeep : AppColors.cream)),
              ),
            ),
        ]),
      );
}

/// Shared segmented control for other screens.
class Segmented<T> extends _Segmented<T> {
  const Segmented({required super.values, required super.value, required super.label, required super.onChanged});
}

/// Fires the music once the first screen is visible.
void startAmbient(WidgetRef ref) {
  final s = ref.read(settingsProvider);
  audio.soundOn = s.sound;
  audio.hapticsOn = s.haptics;
  audio.musicOn = s.music;
  unawaited(audio.startMusic());
}
