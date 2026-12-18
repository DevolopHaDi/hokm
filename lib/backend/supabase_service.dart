import 'dart:async';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/persian.dart';
import '../services/storage.dart';
import 'backend_config.dart';

class LeaderboardEntry {
  final String nickname;
  final int score;
  final int wins;
  final int kots;
  final bool isMe;
  const LeaderboardEntry(this.nickname, this.score, this.wins, this.kots, this.isMe);
}

/// Supabase client layer (free plan: Postgres + RLS + RPC).
/// Every call is optional: failures return null and the app continues offline.
class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();
  bool _initialized = false;

  SupabaseClient? get _client => _initialized ? Supabase.instance.client : null;

  Future<void> init() async {
    if (!kSupabaseConfigured || _initialized) return;
    try {
      await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey).timeout(kRemoteTimeout);
      _initialized = true;
    } catch (_) {
      _initialized = false;
    }
  }

  static String deviceId() {
    var id = Storage.readString(StoreKeys.deviceId);
    if (id == null) {
      final r = Random.secure();
      id = List.generate(24, (_) => r.nextInt(36).toRadixString(36)).join();
      Storage.writeString(StoreKeys.deviceId, id);
    }
    return id;
  }

  /// Reads all server-driven content and returns it in the same shape as the
  /// backup config.json.
  Future<Map<String, dynamic>?> fetchContent() async {
    final c = _client;
    if (c == null) return null;
    try {
      final results = await Future.wait([
        c.from('app_config').select('key,value'),
        c.from('cosmetics').select().eq('active', true).order('sort'),
        c.from('daily_challenges').select().eq('active', true),
        c.from('events').select().eq('active', true),
        c.from('house_ads').select().eq('active', true),
        c.from('products').select().eq('active', true),
      ]);
      final config = <String, dynamic>{for (final r in results[0]) r['key'] as String: r['value']};
      final cosmetics = results[1];
      return {
        'version': 1,
        'config': config,
        'themes': cosmetics.where((r) => r['kind'] == 'table').toList(),
        'card_backs': cosmetics.where((r) => r['kind'] == 'back').toList(),
        'challenges': results[2],
        'events': results[3],
        'ads': results[4],
        'products': results[5],
      };
    } catch (_) {
      return null;
    }
  }

  /// Adds points to this device's row for the current week (server validates).
  Future<bool> submitScore({required String nickname, required int points, required int wins, required int kots}) async {
    final c = _client;
    if (c == null) return false;
    try {
      await c.rpc('submit_score', params: {
        'p_device': deviceId(),
        'p_nickname': nickname,
        'p_points': points,
        'p_wins': wins,
        'p_kots': kots,
      }).timeout(kRemoteTimeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<LeaderboardEntry>?> weeklyLeaderboard() async {
    final c = _client;
    if (c == null) return null;
    try {
      final me = deviceId();
      final rows = await c
          .from('leaderboard')
          .select('nickname,score,wins,kots,device_id')
          .eq('week_start', weekKey(DateTime.now()))
          .order('score', ascending: false)
          .limit(50)
          .timeout(kRemoteTimeout);
      return [
        for (final r in rows)
          LeaderboardEntry(
            r['nickname'] as String? ?? '؟',
            (r['score'] as num?)?.toInt() ?? 0,
            (r['wins'] as num?)?.toInt() ?? 0,
            (r['kots'] as num?)?.toInt() ?? 0,
            r['device_id'] == me,
          )
      ];
    } catch (_) {
      return null;
    }
  }

  /// Fire-and-forget analytics for house ads (impressions/clicks).
  Future<void> logAdEvent(String adId, String kind) async {
    final c = _client;
    if (c == null) return;
    try {
      await c.from('ad_events').insert({'ad_id': adId, 'event': kind, 'device_id': deviceId()});
    } catch (_) {}
  }
}
