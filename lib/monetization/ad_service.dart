import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../backend/remote_content.dart';
import '../backend/remote_models.dart';
import '../backend/supabase_service.dart';
import '../services/profile.dart';
import 'house_ad_widgets.dart';
import 'tapsell_ad_service.dart';

/// Swappable ad network interface. Interstitials are ONLY requested between
/// rounds (never during a hand); rewarded ads are always optional.
abstract class AdService {
  String get name;
  Future<void> init();

  /// Show a between-rounds interstitial. Returns when it is closed.
  Future<void> showInterstitial(BuildContext context);

  /// Show a rewarded ad. Returns true if the reward was earned.
  Future<bool> showRewarded(BuildContext context);
}

/// Self-served ads defined & scheduled on the server (house_ads table / config.json).
typedef Reader = T Function<T>(ProviderListenable<T> provider);

class HouseAdService implements AdService {
  final Reader read;
  HouseAdService(this.read);
  final _rnd = Random();

  @override
  String get name => 'house';

  @override
  Future<void> init() async {}

  HouseAd? pick(String kind) {
    final remote = read(remoteProvider);
    if (!remote.feature('house_ads')) return null;
    final prof = read(profileProvider.notifier);
    final now = DateTime.now();
    final pool = remote.ads.where((a) => a.kind == kind && a.activeAt(now) && prof.adViewsToday(a.id) < a.maxPerDay).toList();
    if (pool.isEmpty) return null;
    final total = pool.fold<int>(0, (s, a) => s + max(1, a.weight));
    var r = _rnd.nextInt(total);
    for (final a in pool) {
      r -= max(1, a.weight);
      if (r < 0) return a;
    }
    return pool.first;
  }

  @override
  Future<void> showInterstitial(BuildContext context) async {
    final ad = pick('banner') ?? pick('popup');
    if (ad == null || !context.mounted) return;
    read(profileProvider.notifier).countAdView(ad.id);
    unawaited(SupabaseService.instance.logAdEvent(ad.id, 'impression'));
    await showHouseAdDialog(context, ad);
  }

  @override
  Future<bool> showRewarded(BuildContext context) async {
    // House version: a short sponsored card with a 5s countdown, then reward.
    if (!context.mounted) return false;
    return await showRewardedHouseAd(context, pick('banner'));
  }
}

/// Picks the active ad provider from remote config: house | tapsell | adad.
final adServiceProvider = Provider<AdService>((ref) {
  final provider = ref.watch(remoteProvider.select((r) => r.cfg<String>('ad_provider', 'house')));
  switch (provider) {
    case 'tapsell':
      return TapsellAdService(fallback: HouseAdService(ref.read));
    case 'adad':
      return AdadAdService(fallback: HouseAdService(ref.read));
    default:
      return HouseAdService(ref.read);
  }
});

/// Called by the game between rounds. Respects no-ads purchase and interval.
Future<void> maybeShowBetweenRoundsAd(BuildContext context, WidgetRef ref) async {
  final remote = ref.read(remoteProvider);
  final profile = ref.read(profileProvider);
  if (profile.noAds || !remote.feature('interstitial_ads')) return;
  final every = remote.cfg<int>('ad_interval_rounds', 3);
  if (every <= 0 || profile.roundsSinceAd < every) return;
  ref.read(profileProvider.notifier).resetAdCounter();
  await ref.read(adServiceProvider).showInterstitial(context);
}
