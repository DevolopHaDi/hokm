import 'package:flutter/widgets.dart';

import 'ad_service.dart';

/// ---------------------------------------------------------------------------
/// Tapsell (تپسل) adapter — READY TO PLUG.
///
/// 1. Add the SDK to pubspec.yaml:          tapsell_plus: ^2.2.0
/// 2. android/build.gradle.kts → allprojects.repositories: maven("https://jitpack.io")
/// 3. Put your keys in lib/backend/backend_config.dart (kTapsellAppKey, zone ids).
/// 4. Uncomment the code below and set "ad_provider": "tapsell" in remote config
///    (admin panel → app_config) — no app update needed to switch back to house ads.
/// ---------------------------------------------------------------------------
// import 'package:tapsell_plus/tapsell_plus.dart';
// import '../backend/backend_config.dart';
class TapsellAdService implements AdService {
  final AdService fallback;
  TapsellAdService({required this.fallback});

  @override
  String get name => 'tapsell';

  @override
  Future<void> init() async {
    // await TapsellPlus.instance.initialize(kTapsellAppKey);
    // await TapsellPlus.instance.setGDPRConsent(true);
    await fallback.init();
  }

  @override
  Future<void> showInterstitial(BuildContext context) async {
    // final id = await TapsellPlus.instance.requestInterstitialAd(kTapsellInterstitialZone);
    // final done = Completer<void>();
    // await TapsellPlus.instance.showInterstitialAd(id,
    //     onClosed: (_) => done.complete(), onError: (_) => done.complete());
    // return done.future;
    return fallback.showInterstitial(context);
  }

  @override
  Future<bool> showRewarded(BuildContext context) async {
    // final id = await TapsellPlus.instance.requestRewardedVideoAd(kTapsellRewardedZone);
    // final done = Completer<bool>();
    // var rewarded = false;
    // await TapsellPlus.instance.showRewardedVideoAd(id,
    //     onRewarded: (_) => rewarded = true,
    //     onClosed: (_) => done.complete(rewarded),
    //     onError: (_) => done.complete(false));
    // return done.future;
    return fallback.showRewarded(context);
  }
}

/// ---------------------------------------------------------------------------
/// Adad (عدد) adapter — same idea; swap via "ad_provider": "adad".
/// Add the Adad SDK per its documentation and fill the TODOs.
/// ---------------------------------------------------------------------------
class AdadAdService implements AdService {
  final AdService fallback;
  AdadAdService({required this.fallback});

  @override
  String get name => 'adad';

  @override
  Future<void> init() => fallback.init(); // TODO: Adad.initialize(token)

  @override
  Future<void> showInterstitial(BuildContext context) => fallback.showInterstitial(context); // TODO: Adad interstitial

  @override
  Future<bool> showRewarded(BuildContext context) => fallback.showRewarded(context); // TODO: Adad rewarded video
}
