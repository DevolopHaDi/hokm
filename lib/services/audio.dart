import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// All sounds are synthesized by tools/gen_audio.py (no external assets).
enum Sfx { swish, place, flip, deal, shuffle, collect, chime, lose, trumpCut, trumpReveal, ace, kot, win, coin, click, pop, tick }

extension on Sfx {
  String get file => switch (this) {
        Sfx.swish => 'card_swish.wav',
        Sfx.place => 'card_place.wav',
        Sfx.flip => 'card_flip.wav',
        Sfx.deal => 'deal.wav',
        Sfx.shuffle => 'shuffle.wav',
        Sfx.collect => 'collect.wav',
        Sfx.chime => 'chime.wav',
        Sfx.lose => 'lose.wav',
        Sfx.trumpCut => 'trump_cut.wav',
        Sfx.trumpReveal => 'trump_reveal.wav',
        Sfx.ace => 'ace.wav',
        Sfx.kot => 'kot.wav',
        Sfx.win => 'win.wav',
        Sfx.coin => 'coin.wav',
        Sfx.click => 'click.wav',
        Sfx.pop => 'pop.wav',
        Sfx.tick => 'tick.wav',
      };
  int get voices => switch (this) { Sfx.deal || Sfx.place || Sfx.swish || Sfx.click => 3, _ => 1 };
}

class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  bool soundOn = true;
  bool musicOn = true;
  bool hapticsOn = true;
  bool _ready = false;
  final Map<Sfx, List<AudioPlayer>> _players = {};
  final Map<Sfx, int> _rr = {};
  AudioPlayer? _music;
  bool _musicPlaying = false;
  Timer? _fade;

  Future<void> init() async {
    if (_ready) return;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
      );
      for (final s in Sfx.values) {
        final list = <AudioPlayer>[];
        for (var i = 0; i < s.voices; i++) {
          final p = AudioPlayer();
          await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setSource(AssetSource('sounds/${s.file}'));
          list.add(p);
        }
        _players[s] = list;
      }
      _ready = true;
    } catch (_) {
      // audio is optional (e.g. in tests)
    }
  }

  void play(Sfx s, {double volume = 1.0}) {
    if (!soundOn || !_ready) return;
    final list = _players[s];
    if (list == null || list.isEmpty) return;
    final i = (_rr[s] ?? 0) % list.length;
    _rr[s] = i + 1;
    final p = list[i];
    unawaited(() async {
      try {
        await p.stop();
        await p.setVolume(volume);
        await p.resume();
      } catch (_) {}
    }());
  }

  Future<void> startMusic() async {
    if (!musicOn || _musicPlaying) return;
    try {
      _music ??= AudioPlayer();
      await _music!.setReleaseMode(ReleaseMode.loop);
      await _music!.setVolume(0);
      await _music!.play(AssetSource('sounds/music.ogg'));
      _musicPlaying = true;
      _fadeTo(0.32);
    } catch (_) {}
  }

  Future<void> stopMusic() async {
    if (!_musicPlaying) return;
    _musicPlaying = false;
    _fadeTo(0, then: () => _music?.pause());
  }

  void _fadeTo(double target, {VoidCallback? then}) {
    _fade?.cancel();
    final m = _music;
    if (m == null) return;
    var v = m.volume;
    const steps = 20;
    final delta = (target - v) / steps;
    var n = 0;
    _fade = Timer.periodic(const Duration(milliseconds: 60), (t) {
      n++;
      v += delta;
      m.setVolume(v.clamp(0, 1));
      if (n >= steps) {
        t.cancel();
        then?.call();
      }
    });
  }

  void setMusic(bool on) {
    musicOn = on;
    on ? startMusic() : stopMusic();
  }

  // ------------------------------------------------------------ haptics
  void lightHaptic() {
    if (hapticsOn) HapticFeedback.lightImpact();
  }

  void mediumHaptic() {
    if (hapticsOn) HapticFeedback.mediumImpact();
  }

  void heavyHaptic() {
    if (hapticsOn) HapticFeedback.heavyImpact();
  }

  void selectionHaptic() {
    if (hapticsOn) HapticFeedback.selectionClick();
  }
}

final audio = AudioService.instance;
