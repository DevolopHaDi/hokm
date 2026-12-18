import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/remote_content.dart';
import '../../core/persian.dart';
import '../../core/theme.dart';
import '../../services/profile.dart';
import 'common.dart';

class StatsScreen extends ConsumerStatefulWidget {
  final int initialTab;
  const StatsScreen({super.key, this.initialTab = 0});
  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profileProvider);
    return LuxPage(
      title: 'آمار و دستاوردها',
      actions: [
        for (final (i, t) in const [(0, 'آمار'), (1, 'چالش روزانه'), (2, 'دستاوردها')])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: GestureDetector(
              onTap: () => setState(() => _tab = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  gradient: _tab == i ? AppColors.goldGradient : null,
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, color: _tab == i ? AppColors.emeraldDeep : AppColors.cream)),
              ),
            ),
          ),
      ],
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0.05, 0), end: Offset.zero).animate(a), child: c)),
        child: switch (_tab) {
          0 => _stats(p),
          1 => _challenge(p),
          _ => _achievements(p),
        },
      ),
    );
  }

  Widget _stats(Profile p) {
    final s = p.stats;
    final rate = s.games == 0 ? 0 : (s.wins * 100 / s.games).round();
    final items = [
      ('🎮', 'بازی‌ها', fa(s.games)),
      ('🏆', 'برد', fa(s.wins)),
      ('💔', 'باخت', fa(s.losses)),
      ('📈', 'درصد برد', '٪${fa(rate)}'),
      ('💥', 'کُت زده', fa(s.kots)),
      ('😩', 'کُت خورده', fa(s.kotted)),
      ('👑', 'حاکم‌کُت', fa(s.hakemKots)),
      ('⚡', 'بُریدن با حکم', fa(s.trumpCuts)),
      ('🔥', 'بهترین رکورد پیاپی', fa(s.bestStreak)),
      ('🎯', 'دورهای برده', fa(s.roundsWon)),
      ('⭐', 'سطح', fa(p.level)),
      ('🪙', 'سکه', faNum(p.coins)),
    ];
    return GridView.count(
      key: const ValueKey('stats'),
      crossAxisCount: 6,
      padding: const EdgeInsets.all(18),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.15,
      children: [
        for (var i = 0; i < items.length; i++)
          Panel(
            padding: const EdgeInsets.all(8),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(items[i].$1, style: const TextStyle(fontSize: 24)),
              Text(items[i].$3, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
              Text(items[i].$2, style: const TextStyle(fontSize: 11.5, color: AppColors.muted), textAlign: TextAlign.center),
            ]),
          ).animate().fadeIn(delay: (i * 45).ms).scale(begin: const Offset(0.85, 0.85), curve: Curves.easeOutBack),
      ],
    );
  }

  Widget _challenge(Profile p) {
    final prof = ref.read(profileProvider.notifier);
    final c = prof.todayChallenge();
    final remote = ref.watch(remoteProvider);
    if (c == null) {
      return const Center(key: ValueKey('noch'), child: Text('امروز چالشی تعریف نشده است.'));
    }
    final progress = prof.challengeProgressFor(c);
    final done = progress >= c.target;
    final mult = remote.coinMultiplier;
    return Center(
      key: const ValueKey('ch'),
      child: Panel(
        highlight: done,
        padding: const EdgeInsets.all(24),
        child: SizedBox(
          width: 460,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(done ? '✅' : '🎯', style: const TextStyle(fontSize: 52)).animate().scale(curve: Curves.elasticOut, duration: 900.ms),
            const Text('چالش امروز', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 6),
            Text(c.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress / c.target),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 14, color: AppColors.gold, backgroundColor: Colors.white12),
              ),
            ),
            const SizedBox(height: 8),
            Text('${fa(progress)} از ${fa(c.target)}', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Text('جایزه: 🪙 ${faNum((c.reward * mult).round())}${mult > 1 ? ' (رویداد ×${fa(mult.toStringAsFixed(0))})' : ''}',
                style: const TextStyle(fontSize: 16, color: AppColors.goldLight)),
            if (done) const Text('جایزه به حساب شما اضافه شد. فردا چالش تازه!', style: TextStyle(color: AppColors.turquoise)),
          ]),
        ),
      ),
    );
  }

  Widget _achievements(Profile p) => GridView.count(
        key: const ValueKey('ach'),
        crossAxisCount: 5,
        padding: const EdgeInsets.all(18),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.05,
        children: [
          for (var i = 0; i < achievements.length; i++)
            () {
              final a = achievements[i];
              final got = p.unlocked.containsKey(a.id);
              return Panel(
                highlight: got,
                padding: const EdgeInsets.all(8),
                child: Opacity(
                  opacity: got ? 1 : 0.45,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(got ? a.icon : '🔒', style: const TextStyle(fontSize: 28)),
                    Text(a.title, style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.goldLight), textAlign: TextAlign.center),
                    Text(a.desc, style: const TextStyle(fontSize: 11, color: AppColors.muted), textAlign: TextAlign.center),
                    Text('🪙 ${fa(a.reward)}', style: const TextStyle(fontSize: 11.5)),
                  ]),
                ),
              ).animate().fadeIn(delay: (i * 50).ms).slideY(begin: 0.2, end: 0);
            }(),
        ],
      );
}
