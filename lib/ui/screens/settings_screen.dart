import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/backend_config.dart';
import '../../backend/remote_content.dart';
import '../../core/persian.dart';
import '../../core/theme.dart';
import '../../engine/ai.dart';
import '../../monetization/purchase_service.dart';
import '../../services/audio.dart';
import '../../services/perf.dart';
import '../../services/settings.dart';
import 'common.dart';
import 'home_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _nick = TextEditingController(text: ref.read(settingsProvider).nickname);

  @override
  void dispose() {
    _nick.dispose();
    super.dispose();
  }

  void _set(Settings Function(Settings) f) => ref.read(settingsProvider.notifier).update(f);

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final slow = ref.watch(slowDeviceProvider);
    final remote = ref.watch(remoteProvider);
    final tiles = <Widget>[
      _section('صدا و لرزش', [
        _switch('صداهای بازی', Icons.volume_up_rounded, s.sound, (v) {
          _set((x) => x.copyWith(sound: v));
          audio.soundOn = v;
          if (v) audio.play(Sfx.click);
        }),
        _switch('موسیقی بی‌کلام', Icons.music_note_rounded, s.music, (v) {
          _set((x) => x.copyWith(music: v));
          audio.setMusic(v);
        }),
        _switch('لرزش (Haptic)', Icons.vibration_rounded, s.haptics, (v) {
          _set((x) => x.copyWith(haptics: v));
          audio.hapticsOn = v;
          audio.mediumHaptic();
        }),
      ]),
      _section('بازی', [
        _row('سرعت بازی ربات‌ها', Icons.speed_rounded,
            Segmented<BotSpeed>(values: BotSpeed.values, value: s.botSpeed, label: (b) => b.faName, onChanged: (b) => _set((x) => x.copyWith(botSpeed: b)))),
        _row('سطح پیش‌فرض ربات‌ها', Icons.psychology_rounded,
            Segmented<BotLevel>(values: BotLevel.values, value: s.level, label: (b) => b.faName, onChanged: (b) => _set((x) => x.copyWith(level: b)))),
        _row('امتیاز پایان بازی', Icons.flag_rounded,
            Segmented<int>(values: const [3, 5, 7], value: s.targetScore, label: (b) => fa(b), onChanged: (b) => _set((x) => x.copyWith(targetScore: b)))),
        _switch('حالت راهنما (درخشش کارت پیشنهادی)', Icons.lightbulb_rounded, s.hints, (v) => _set((x) => x.copyWith(hints: v))),
        _switch('تایمر نوبت (۲۵ ثانیه)', Icons.timer_rounded, s.turnTimer, (v) => _set((x) => x.copyWith(turnTimer: v))),
      ]),
      _section('گرافیک', [
        _row(
          'کاهش انیمیشن',
          Icons.animation_rounded,
          Segmented<ReduceAnim>(values: ReduceAnim.values, value: s.reduceAnim, label: (b) => b.faName, onChanged: (b) => _set((x) => x.copyWith(reduceAnim: b))),
          sub: s.reduceAnim == ReduceAnim.auto ? (slow ? 'دستگاه کند تشخیص داده شد: افکت‌ها سبک شدند' : 'افکت‌ها کامل (دستگاه روان است)') : null,
        ),
      ]),
      _section('حساب', [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(children: [
            const Icon(Icons.badge_rounded, color: AppColors.goldLight),
            const SizedBox(width: 12),
            const Text('نام مستعار (جدول هفتگی)'),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _nick,
                maxLength: 16,
                decoration: const InputDecoration(counterText: '', isDense: true, hintText: 'مثلاً: استاد حکم'),
                onChanged: (v) => _set((x) => x.copyWith(nickname: v.trim())),
              ),
            ),
          ]),
        ),
        ListTile(
          leading: const Icon(Icons.restore_rounded, color: AppColors.goldLight),
          title: const Text('بازیابی خریدهای مایکت'),
          onTap: () async {
            await ref.read(purchaseServiceProvider).restore();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('خریدها بررسی شد')));
            }
          },
        ),
        ListTile(
          leading: const Icon(Icons.school_rounded, color: AppColors.goldLight),
          title: const Text('نمایش دوبارهٔ آموزش در شروع سریع'),
          onTap: () {
            _set((x) => x.copyWith(tutorialDone: false));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('آموزش دوباره فعال شد')));
          },
        ),
      ]),
      Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          'نسخهٔ ${fa(kAppVersionName)} (${fa(kAppVersionCode)}) • منبع تنظیمات: ${switch (remote.source) {
            ContentSource.supabase => 'سرور',
            ContentSource.backup => 'سرور پشتیبان',
            ContentSource.cache => 'حافظهٔ ذخیره',
            ContentSource.builtIn => 'داخلی',
          }}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ),
    ];
    return LuxPage(
      title: 'تنظیمات',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(60, 6, 60, 20),
        children: [for (var i = 0; i < tiles.length; i++) tiles[i].animate().fadeIn(delay: (i * 80).ms).slideY(begin: 0.15, end: 0)],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Panel(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.goldLight, fontSize: 15)),
            const SizedBox(height: 4),
            ...children,
          ]),
        ),
      );

  Widget _switch(String title, IconData icon, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
        dense: true,
        secondary: Icon(icon, color: AppColors.goldLight),
        title: Text(title),
        value: value,
        onChanged: onChanged,
      );

  Widget _row(String title, IconData icon, Widget control, {String? sub}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(children: [
          Icon(icon, color: AppColors.goldLight),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title),
              if (sub != null) Text(sub, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
            ]),
          ),
          control,
        ]),
      );
}
