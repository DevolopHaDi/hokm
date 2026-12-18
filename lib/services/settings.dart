import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/ai.dart';
import 'storage.dart';

enum BotSpeed { slow, normal, fast }

extension BotSpeedX on BotSpeed {
  double get factor => const [1.45, 1.0, 0.55][index];
  String get faName => const ['آرام', 'معمولی', 'سریع'][index];
}

/// 0 = automatic (decided by measured frame times), 1 = always reduced, 2 = full effects.
enum ReduceAnim { auto, on, off }

extension ReduceAnimX on ReduceAnim {
  String get faName => const ['خودکار', 'روشن', 'خاموش'][index];
}

class Settings {
  final bool sound;
  final bool music;
  final bool haptics;
  final bool hints;
  final BotSpeed botSpeed;
  final ReduceAnim reduceAnim;
  final BotLevel level;
  final int targetScore;
  final String tableTheme;
  final String cardBack;
  final String nickname;
  final bool tutorialDone;
  final bool turnTimer;

  const Settings({
    this.sound = true,
    this.music = true,
    this.haptics = true,
    this.hints = true,
    this.botSpeed = BotSpeed.normal,
    this.reduceAnim = ReduceAnim.auto,
    this.level = BotLevel.medium,
    this.targetScore = 7,
    this.tableTheme = 'emerald',
    this.cardBack = 'royal',
    this.nickname = '',
    this.tutorialDone = false,
    this.turnTimer = true,
  });

  Settings copyWith({
    bool? sound,
    bool? music,
    bool? haptics,
    bool? hints,
    BotSpeed? botSpeed,
    ReduceAnim? reduceAnim,
    BotLevel? level,
    int? targetScore,
    String? tableTheme,
    String? cardBack,
    String? nickname,
    bool? tutorialDone,
    bool? turnTimer,
  }) =>
      Settings(
        sound: sound ?? this.sound,
        music: music ?? this.music,
        haptics: haptics ?? this.haptics,
        hints: hints ?? this.hints,
        botSpeed: botSpeed ?? this.botSpeed,
        reduceAnim: reduceAnim ?? this.reduceAnim,
        level: level ?? this.level,
        targetScore: targetScore ?? this.targetScore,
        tableTheme: tableTheme ?? this.tableTheme,
        cardBack: cardBack ?? this.cardBack,
        nickname: nickname ?? this.nickname,
        tutorialDone: tutorialDone ?? this.tutorialDone,
        turnTimer: turnTimer ?? this.turnTimer,
      );

  Map<String, dynamic> toJson() => {
        'sound': sound,
        'music': music,
        'haptics': haptics,
        'hints': hints,
        'botSpeed': botSpeed.index,
        'reduceAnim': reduceAnim.index,
        'level': level.index,
        'target': targetScore,
        'table': tableTheme,
        'back': cardBack,
        'nick': nickname,
        'tut': tutorialDone,
        'timer': turnTimer,
      };

  factory Settings.fromJson(Map<String, dynamic> j) {
    const d = Settings();
    T pick<T>(List<T> values, dynamic i, T def) => (i is int && i >= 0 && i < values.length) ? values[i] : def;
    return Settings(
      sound: j['sound'] as bool? ?? d.sound,
      music: j['music'] as bool? ?? d.music,
      haptics: j['haptics'] as bool? ?? d.haptics,
      hints: j['hints'] as bool? ?? d.hints,
      botSpeed: pick(BotSpeed.values, j['botSpeed'], d.botSpeed),
      reduceAnim: pick(ReduceAnim.values, j['reduceAnim'], d.reduceAnim),
      level: pick(BotLevel.values, j['level'], d.level),
      targetScore: j['target'] as int? ?? d.targetScore,
      tableTheme: j['table'] as String? ?? d.tableTheme,
      cardBack: j['back'] as String? ?? d.cardBack,
      nickname: j['nick'] as String? ?? d.nickname,
      tutorialDone: j['tut'] as bool? ?? d.tutorialDone,
      turnTimer: j['timer'] as bool? ?? d.turnTimer,
    );
  }
}

class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() {
    final m = Storage.readMap(StoreKeys.settings);
    return m == null ? const Settings() : Settings.fromJson(m);
  }

  void update(Settings Function(Settings s) f) {
    state = f(state);
    Storage.writeMap(StoreKeys.settings, state.toJson());
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);
