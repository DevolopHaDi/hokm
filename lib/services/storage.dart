import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

/// Thin wrapper over Hive. Values are stored as JSON strings so no adapters /
/// code generation are needed and the format stays portable.
class Storage {
  static late Box<String> _box;
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    await Hive.initFlutter('hokm');
    _box = await Hive.openBox<String>('hokm_store');
    _ready = true;
  }

  /// For tests.
  static Future<void> initForTest(String path) async {
    Hive.init(path);
    _box = await Hive.openBox<String>('hokm_store_test');
    _ready = true;
  }

  static Map<String, dynamic>? readMap(String key) {
    if (!_ready) return null;
    final s = _box.get(key);
    if (s == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(s) as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeMap(String key, Map<String, dynamic> v) async {
    if (!_ready) return;
    await _box.put(key, jsonEncode(v));
  }

  static Future<void> delete(String key) async {
    if (!_ready) return;
    await _box.delete(key);
  }

  static String? readString(String key) => _ready ? _box.get(key) : null;
  static Future<void> writeString(String key, String v) async {
    if (_ready) await _box.put(key, v);
  }
}

class StoreKeys {
  static const settings = 'settings';
  static const profile = 'profile';
  static const savedGame = 'saved_game';
  static const remoteCache = 'remote_cache';
  static const deviceId = 'device_id';
}
