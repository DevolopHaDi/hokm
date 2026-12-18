import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../engine/ai.dart';
import '../services/storage.dart';
import 'backend_config.dart';
import 'default_content.dart';
import 'remote_models.dart';
import 'supabase_service.dart';

enum ContentSource { builtIn, cache, supabase, backup }

/// Everything the server can change without an app update.
class RemoteContent {
  final Map<String, dynamic> raw;
  final ContentSource source;
  final Map<String, dynamic> config;
  final List<TableThemeDef> themes;
  final List<CardBackDef> backs;
  final List<ChallengeDef> challenges;
  final List<EventDef> events;
  final List<HouseAd> ads;
  final List<ProductDef> products;

  RemoteContent._(this.raw, this.source, this.config, this.themes, this.backs, this.challenges, this.events, this.ads, this.products);

  factory RemoteContent.fromJson(Map<String, dynamic> j, ContentSource src, {Map<String, dynamic>? defaults}) {
    final d = defaults ?? (jsonDecode(kDefaultContentJson) as Map<String, dynamic>);
    List<T> list<T>(String k, T Function(Map) f) {
      final v = j[k] ?? d[k];
      if (v is! List) return [];
      final out = <T>[];
      for (final e in v) {
        if (e is Map && (e['active'] ?? true) == true) {
          try {
            out.add(f(e));
          } catch (_) {}
        }
      }
      return out;
    }

    final cfg = <String, dynamic>{...(d['config'] as Map? ?? {}).cast<String, dynamic>(), ...(j['config'] as Map? ?? {}).cast<String, dynamic>()};
    final themes = list('themes', TableThemeDef.fromJson)..sort((a, b) => a.sort.compareTo(b.sort));
    final backs = list('card_backs', CardBackDef.fromJson)..sort((a, b) => a.sort.compareTo(b.sort));
    return RemoteContent._(
      j,
      src,
      cfg,
      themes.isEmpty ? list('themes', TableThemeDef.fromJson) : themes,
      backs,
      list('challenges', ChallengeDef.fromJson),
      list('events', EventDef.fromJson),
      list('ads', HouseAd.fromJson),
      list('products', ProductDef.fromJson),
    );
  }

  static RemoteContent builtIn() =>
      RemoteContent.fromJson(jsonDecode(kDefaultContentJson) as Map<String, dynamic>, ContentSource.builtIn);

  // ------------------------------------------------------------ helpers
  T cfg<T>(String key, T fallback) {
    final v = config[key];
    if (v is T) return v;
    if (fallback is int && v is num) return v.toInt() as T;
    if (fallback is double && v is num) return v.toDouble() as T;
    return fallback;
  }

  bool feature(String name) {
    final f = config['features'];
    if (f is Map && f[name] is bool) return f[name] as bool;
    return true;
  }

  BotTuning tuning(BotLevel l) {
    final t = config['bot_tuning'];
    if (t is Map && t[l.name] is Map) return BotTuning.fromJson(t[l.name] as Map, l);
    return BotTuning.defaults(l);
  }

  Announcement? get announcement => Announcement.fromJson(config['announcement']);

  List<int> get dailyLoginRewards {
    final v = config['daily_login_rewards'];
    if (v is List && v.isNotEmpty) return v.map((e) => (e as num).toInt()).toList();
    return const [30, 40, 50, 70, 90, 120, 200];
  }

  EventDef? activeEvent([DateTime? now]) {
    if (!feature('events')) return null;
    final t = now ?? DateTime.now();
    for (final e in events) {
      if (e.activeAt(t)) return e;
    }
    return null;
  }

  double get coinMultiplier => activeEvent()?.coinMultiplier ?? 1;

  TableThemeDef themeById(String id) =>
      themes.firstWhere((t) => t.id == id, orElse: () => themes.isNotEmpty ? themes.first : RemoteContent.builtIn().themes.first);
  CardBackDef backById(String id) =>
      backs.firstWhere((t) => t.id == id, orElse: () => backs.isNotEmpty ? backs.first : RemoteContent.builtIn().backs.first);

  /// Today's challenge: an explicitly dated one, else a deterministic rotation.
  ChallengeDef? challengeFor(String day) {
    if (challenges.isEmpty) return null;
    for (final c in challenges) {
      if (c.date == day) return c;
    }
    final pool = challenges.where((c) => c.date == null).toList();
    if (pool.isEmpty) return null;
    final h = day.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7fffffff);
    return pool[h % pool.length];
  }
}

/// Loads content: built-in → Hive cache → Supabase → backup JSON (GitHub Pages).
class RemoteContentNotifier extends Notifier<RemoteContent> {
  bool _refreshing = false;

  @override
  RemoteContent build() {
    final cached = Storage.readMap(StoreKeys.remoteCache);
    if (cached != null) {
      try {
        return RemoteContent.fromJson(cached, ContentSource.cache);
      } catch (_) {}
    }
    return RemoteContent.builtIn();
  }

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      Map<String, dynamic>? data;
      var src = ContentSource.supabase;
      if (kSupabaseConfigured) {
        data = await SupabaseService.instance.fetchContent().timeout(kRemoteTimeout, onTimeout: () => null);
      }
      if (data == null) {
        src = ContentSource.backup;
        data = await _fetchJson(kBackupConfigUrl) ?? await _fetchJson(kRemoteConfigUrl);
      }
      if (data != null) {
        await Storage.writeMap(StoreKeys.remoteCache, data);
        state = RemoteContent.fromJson(data, src);
      }
    } catch (_) {
      // offline: keep cache / built-in content silently
    } finally {
      _refreshing = false;
    }
  }

  static Future<Map<String, dynamic>?> _fetchJson(String url) async {
    try {
      final r = await http.get(Uri.parse('$url?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}')).timeout(kRemoteTimeout);
      if (r.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return j is Map<String, dynamic> ? j : null;
    } catch (_) {
      return null;
    }
  }
}

final remoteProvider = NotifierProvider<RemoteContentNotifier, RemoteContent>(RemoteContentNotifier.new);
