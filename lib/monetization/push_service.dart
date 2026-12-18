/// Push notifications WITHOUT Google/FCM.
///
/// Options that work inside Iran with a free plan:
///  * Myket push (پوش مایکت) – via the Myket developer panel (no SDK needed for
///    "app update" notifications sent by the store itself).
///  * Pushe (پوشه) / Najva (نجوا) – Iranian push services with free tiers.
///
/// The app talks to [PushService] only, so the provider can be swapped freely.
/// Until an SDK is plugged in, [InAppInboxPushService] shows server messages
/// (announcement banner / popup ads from Supabase) when the app is opened.
abstract class PushService {
  Future<void> init();
  Future<String?> deviceToken();
  Future<void> subscribe(String topic);
}

class InAppInboxPushService implements PushService {
  @override
  Future<void> init() async {}
  @override
  Future<String?> deviceToken() async => null;
  @override
  Future<void> subscribe(String topic) async {}
}

/// ---------------------------------------------------------------------------
/// Pushe adapter (TODO): add `pushe_flutter` to pubspec, set your manifest
/// token per Pushe docs, then implement the three methods below.
/// ---------------------------------------------------------------------------
class PushePushService implements PushService {
  @override
  Future<void> init() async {
    // await Pushe.initialize();
  }

  @override
  Future<String?> deviceToken() async => null; // await Pushe.getDeviceId();

  @override
  Future<void> subscribe(String topic) async {
    // await Pushe.subscribe(topic);
  }
}

final PushService pushService = InAppInboxPushService();
