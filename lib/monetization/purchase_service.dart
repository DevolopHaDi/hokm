import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myket_iap/myket_iap.dart';
import 'package:myket_iap/util/iab_result.dart';
import 'package:myket_iap/util/inventory.dart';
import 'package:myket_iap/util/purchase.dart';

import '../backend/backend_config.dart';
import '../backend/remote_models.dart';
import '../services/profile.dart';

enum PurchaseStatus { success, cancelled, failed, unavailable }

/// Store-agnostic in-app purchase interface (Myket today; Bazaar etc. later).
abstract class PurchaseService {
  Future<bool> init();
  Future<PurchaseStatus> buy(ProductDef product);
  Future<void> restore();
}

/// Myket in-app billing via the free `myket_iap` plugin.
/// Requires the Myket app on the device and kMyketRsaKey in backend_config.dart.
class MyketPurchaseService implements PurchaseService {
  final Ref ref;
  MyketPurchaseService(this.ref);
  bool _ready = false;

  bool get _configured => !kMyketRsaKey.startsWith('YOUR-');

  @override
  Future<bool> init() async {
    if (_ready) return true;
    if (!_configured) return false;
    try {
      final IabResult? r = await MyketIAP.init(rsaKey: kMyketRsaKey, enableDebugLogging: false);
      _ready = r?.isSuccess() ?? false;
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  @override
  Future<PurchaseStatus> buy(ProductDef p) async {
    if (!await init()) return PurchaseStatus.unavailable;
    try {
      final res = await MyketIAP.launchPurchaseFlow(sku: p.sku, payload: 'hokm-${DateTime.now().millisecondsSinceEpoch}');
      final IabResult? result = res[MyketIAP.RESULT];
      final Purchase? purchase = res[MyketIAP.PURCHASE];
      if (result == null || !result.isSuccess() || purchase == null) {
        return (result?.mResponse == 1 || result?.mResponse == -1005) ? PurchaseStatus.cancelled : PurchaseStatus.failed;
      }
      if (p.consumable) {
        await MyketIAP.consume(purchase: purchase);
      }
      _grant(p);
      return PurchaseStatus.success;
    } catch (_) {
      return PurchaseStatus.failed;
    }
  }

  void _grant(ProductDef p) {
    final prof = ref.read(profileProvider.notifier);
    switch (p.kind) {
      case 'coins':
        prof.addCoins(p.amount);
      case 'no_ads':
        prof.setNoAds();
      case 'theme':
        prof.own(theme: p.itemId);
      case 'back':
        prof.own(back: p.itemId);
    }
  }

  /// Restores non-consumables (no-ads, premium themes) after reinstall.
  @override
  Future<void> restore() async {
    if (!await init()) return;
    try {
      final res = await MyketIAP.queryInventory(querySkuDetails: false);
      final Inventory? inv = res[MyketIAP.INVENTORY];
      if (inv == null) return;
      final products = <ProductDef>[];
      for (final sku in inv.mPurchaseMap.keys) {
        products.add(ProductDef(sku: '$sku', title: '', kind: _kindFromSku('$sku'), itemId: _itemFromSku('$sku')));
      }
      for (final p in products) {
        if (p.kind != 'coins') _grant(p);
      }
    } catch (_) {}
  }

  static String _kindFromSku(String sku) {
    if (sku == 'no_ads') return 'no_ads';
    if (sku.startsWith('theme_')) return 'theme';
    if (sku.startsWith('back_')) return 'back';
    return 'coins';
  }

  static String? _itemFromSku(String sku) {
    if (sku.startsWith('theme_')) return sku.substring(6);
    if (sku.startsWith('back_')) return sku.substring(5);
    return null;
  }
}

final purchaseServiceProvider = Provider<PurchaseService>((ref) => MyketPurchaseService(ref));
