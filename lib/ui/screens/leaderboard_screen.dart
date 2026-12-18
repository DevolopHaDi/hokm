import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/backend_config.dart';
import '../../backend/supabase_service.dart';
import '../../core/persian.dart';
import '../../core/theme.dart';
import '../../services/profile.dart';
import '../../services/settings.dart';
import 'common.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  List<LeaderboardEntry>? _rows;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await SupabaseService.instance.weeklyLeaderboard();
    if (mounted) {
      setState(() {
        _rows = r;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profileProvider);
    final nick = ref.watch(settingsProvider).nickname;
    return LuxPage(
      title: 'جدول امتیازات هفتگی',
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, color: AppColors.goldLight))],
      child: Row(children: [
        SizedBox(
          width: 250,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Panel(
              highlight: true,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('امتیاز این هفتهٔ شما', style: TextStyle(color: AppColors.muted)),
                Text(fa(p.weekKeyStr == weekKey(DateTime.now()) ? p.weekScore : 0),
                    style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
                Text(nick.isEmpty ? 'نام مستعار را در تنظیمات وارد کنید' : nick, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                const Text('برد: ۱۰ امتیاز • باخت: ۲ امتیاز\nجدول هر شنبه از نو شروع می‌شود.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: AppColors.muted, height: 1.7)),
              ]),
            ),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: _loading
                ? const Center(key: ValueKey('l'), child: CircularProgressIndicator(color: AppColors.gold))
                : _rows == null
                    ? Center(
                        key: const ValueKey('off'),
                        child: Text(
                          kSupabaseConfigured ? 'اتصال به سرور برقرار نشد؛ بعداً دوباره امتحان کنید.' : 'جدول آنلاین هنوز به سرور وصل نشده است.',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      )
                    : ListView.builder(
                        key: const ValueKey('list'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 24, 16),
                        itemCount: _rows!.length,
                        itemBuilder: (_, i) {
                          final e = _rows![i];
                          final medal = i < 3 ? ['🥇', '🥈', '🥉'][i] : fa(i + 1);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Panel(
                              highlight: e.isMe,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              child: Row(children: [
                                SizedBox(width: 36, child: Text(medal, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
                                Expanded(child: Text(e.nickname, style: const TextStyle(fontWeight: FontWeight.w700))),
                                Text('${fa(e.wins)} برد', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                const SizedBox(width: 16),
                                Text(fa(e.score), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
                              ]),
                            ),
                          ).animate().fadeIn(delay: (i * 40).ms).slideX(begin: 0.15, end: 0);
                        },
                      ),
          ),
        ),
      ]),
    );
  }
}
