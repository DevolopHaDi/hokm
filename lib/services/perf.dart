import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings.dart';

/// Watches real frame timings; if the device struggles (avg frame > 20ms) the
/// game automatically switches to light effects (fewer particles, no blur/shake).
class PerfMonitor extends Notifier<bool> {
  final List<int> _samples = [];
  bool _attached = false;

  @override
  bool build() {
    if (!_attached) {
      _attached = true;
      SchedulerBinding.instance.addTimingsCallback(_onTimings);
    }
    return false; // "device is slow"
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      _samples.add(t.totalSpan.inMicroseconds);
    }
    if (_samples.length >= 180) {
      _samples.sort();
      // 75th percentile robust to single hitches
      final p75 = _samples[(_samples.length * 0.75).floor()];
      _samples.clear();
      final slow = p75 > 20000;
      if (slow && !state) state = true;
    }
  }
}

final slowDeviceProvider = NotifierProvider<PerfMonitor, bool>(PerfMonitor.new);

/// true → use lighter effects.
final reducedFxProvider = Provider<bool>((ref) {
  final mode = ref.watch(settingsProvider.select((s) => s.reduceAnim));
  switch (mode) {
    case ReduceAnim.on:
      return true;
    case ReduceAnim.off:
      return false;
    case ReduceAnim.auto:
      return ref.watch(slowDeviceProvider);
  }
});
