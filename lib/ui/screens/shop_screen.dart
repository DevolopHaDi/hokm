import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/remote_content.dart';
import '../../backend/remote_models.dart';
import '../../core/persian.dart';
import '../../core/theme.dart';
import '../../engine/cards.dart';
import '../../monetization/ad_service.dart';
import '../../monetization/purchase_service.dart';
import '../../services/audio.dart';
import '../../services/profile.dart';
import '../../services/settings.dart';
import '../widgets/card_painter.dart';
import '../widgets/lux.dart';
import '../widgets/table_painter.dart';
import 'common.dart';

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});
  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final remote = ref.watch(remoteProvider);
    final p = ref.watch(profileProvider);
    return LuxPage(
      title: 'فروشگاه',
      actions: [
        for (final (i, t) in const [(0, 'میز'), (1, 'پشت کارت'), (2, 'سکه و ویژه')])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: GestureDetector(
              onTap: () => setState(() => _tab = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  gradient: _tab == i ? AppColors.goldGradient : null,
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, color: _tab == i ? AppColors.emeraldDeep : AppColors.cream)),
              ),
            ),
          ),
        const SizedBox(width: 12),
        Text('🪙 ${faNum(p.coins)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
      ],
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: switch (_tab) {
          0 => _themes(remote, p),
          1 => _backs(remote, p),
          _ => _coins(remote, p),
        },
      ),
    );
  }

  bool _visible(String? eventId, bool owned, RemoteContent r) {
    if (eventId == null || owned) return true;
    return r.activeEvent()?.id == eventId;
  }

  Widget _themes(RemoteContent r, Profile p) {
    final s = ref.watch(settingsProvider);
    final items = r.themes.where((t) => _visible(t.eventId, p.ownedThemes.contains(t.id), r)).toList();
    return ListView.separated(
      key: const ValueKey('themes'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(18),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(width: 14),
      itemBuilder: (_, i) {
        final t = items[i];
        final owned = p.ownedThemes.contains(t.id);
        final selected = s.tableTheme == t.id;
        return _ItemCard(
          title: t.name,
          badge: t.eventId != null ? 'ویژهٔ رویداد' : (t.sku != null ? 'ویژه' : null),
          selected: selected,
          preview: _TablePreview(theme: t),
          action: _action(owned: owned, selected: selected, price: t.price, sku: t.sku, r: r, onSelect: () {
            ref.read(settingsProvider.notifier).update((x) => x.copyWith(tableTheme: t.id));
          }, onBuy: () => _buyCoins(t.price, () => ref.read(profileProvider.notifier).own(theme: t.id))),
        ).animate().fadeIn(delay: (i * 70).ms).slideX(begin: 0.2, end: 0);
      },
    );
  }

  Widget _backs(RemoteContent r, Profile p) {
    final s = ref.watch(settingsProvider);
    final items = r.backs.where((t) => _visible(t.eventId, p.ownedBacks.contains(t.id), r)).toList();
    return ListView.separated(
      key: const ValueKey('backs'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(18),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(width: 14),
      itemBuilder: (_, i) {
        final b = items[i];
        final owned = p.ownedBacks.contains(b.id);
        final selected = s.cardBack == b.id;
        return _ItemCard(
          title: b.name,
          badge: b.eventId != null ? 'ویژهٔ رویداد' : (b.sku != null ? 'ویژه' : null),
          selected: selected,
          preview: _FlipPreview(back: b),
          action: _action(owned: owned, selected: selected, price: b.price, sku: b.sku, r: r, onSelect: () {
            ref.read(settingsProvider.notifier).update((x) => x.copyWith(cardBack: b.id));
          }, onBuy: () => _buyCoins(b.price, () => ref.read(profileProvider.notifier).own(back: b.id))),
        ).animate().fadeIn(delay: (i * 70).ms).slideX(begin: 0.2, end: 0);
      },
    );
  }

  Widget _coins(RemoteContent r, Profile p) {
    final rewarded = r.cfg<int>('rewarded_coins', 60);
    final products = r.feature('iap') ? r.products.where((x) => x.kind == 'coins' || x.kind == 'no_ads').toList() : <ProductDef>[];
    return ListView(
      key: const ValueKey('coins'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(18),
      children: [
        if (r.feature('rewarded_ads'))
          _ItemCard(
            title: 'سکهٔ رایگان',
            badge: 'تبلیغ',
            preview: Center(child: Text('🎬\n🪙 +${fa(rewarded)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, height: 1.4))),
            action: GoldButton(
              label: 'تماشا',
              small: true,
              icon: Icons.play_circle_fill_rounded,
              onTap: () async {
                final ok = await ref.read(adServiceProvider).showRewarded(context);
                if (ok) {
                  ref.read(profileProvider.notifier).addCoins(rewarded);
                  audio.play(Sfx.coin);
                }
              },
            ),
          ).animate().fadeIn(),
        for (final (i, prod) in products.indexed)
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: _ItemCard(
              title: prod.title,
              badge: prod.kind == 'no_ads' ? 'محبوب' : null,
              selected: prod.kind == 'no_ads' && p.noAds,
              preview: Center(
                child: Text(prod.kind == 'no_ads' ? '🚫📺' : '🪙\n${faNum(prod.amount)}',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.goldLight, height: 1.3)),
              ),
              action: prod.kind == 'no_ads' && p.noAds
                  ? const Text('فعال است ✓', style: TextStyle(color: AppColors.turquoise, fontWeight: FontWeight.w800))
                  : GoldButton(label: prod.priceLabel.isEmpty ? 'خرید' : prod.priceLabel, small: true, onTap: () => _buyIap(prod)),
            ).animate().fadeIn(delay: (100 + i * 70).ms).slideX(begin: 0.2, end: 0),
          ),
      ],
    );
  }

  Widget _action({
    required bool owned,
    required bool selected,
    required int price,
    required String? sku,
    required RemoteContent r,
    required VoidCallback onSelect,
    required VoidCallback onBuy,
  }) {
    if (selected) return const Text('انتخاب شده ✓', style: TextStyle(color: AppColors.turquoise, fontWeight: FontWeight.w800));
    if (owned) return GoldButton(label: 'انتخاب', small: true, outlined: true, onTap: onSelect);
    if (sku != null) {
      final prod = r.products.where((x) => x.sku == sku).firstOrNull;
      return GoldButton(label: prod?.priceLabel ?? 'خرید', small: true, icon: Icons.shopping_bag_rounded, onTap: prod == null ? null : () => _buyIap(prod));
    }
    return GoldButton(label: '🪙 ${faNum(price)}', small: true, onTap: onBuy);
  }

  Future<void> _buyCoins(int price, VoidCallback grant) async {
    final ok = ref.read(profileProvider.notifier).spend(price);
    if (ok) {
      grant();
      audio.play(Sfx.coin);
      audio.mediumHaptic();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('سکهٔ کافی ندارید — با تماشای تبلیغ یا بستهٔ سکه شارژ کنید')));
    }
  }

  Future<void> _buyIap(ProductDef p) async {
    final st = await ref.read(purchaseServiceProvider).buy(p);
    if (!mounted) return;
    final msg = switch (st) {
      PurchaseStatus.success => 'خرید موفق بود 🎉',
      PurchaseStatus.cancelled => 'خرید لغو شد',
      PurchaseStatus.unavailable => 'پرداخت مایکت در دسترس نیست (برنامهٔ مایکت نصب و کلید پرداخت تنظیم شده باشد)',
      PurchaseStatus.failed => 'خرید انجام نشد',
    };
    if (st == PurchaseStatus.success) audio.play(Sfx.coin);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _ItemCard extends StatelessWidget {
  final String title;
  final String? badge;
  final bool selected;
  final Widget preview;
  final Widget action;
  const _ItemCard({required this.title, this.badge, this.selected = false, required this.preview, required this.action});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: Panel(
        highlight: selected,
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(12), child: preview)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: AppColors.ruby, borderRadius: BorderRadius.circular(8)),
                child: Text(badge!, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800)),
              ),
          ]),
          const SizedBox(height: 8),
          SizedBox(height: 38, child: Center(child: action)),
        ]),
      ),
    );
  }
}

/// Animated table preview: a card glides across the felt.
class _TablePreview extends StatefulWidget {
  final TableThemeDef theme;
  const _TablePreview({required this.theme});
  @override
  State<_TablePreview> createState() => _TablePreviewState();
}

class _TablePreviewState extends State<_TablePreview> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final back = RemoteContentDefaults.back;
    return LayoutBuilder(builder: (_, cons) {
      return Stack(children: [
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: TablePainter(widget.theme, lite: true)))),
        AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final t = _c.value;
            final x = cons.maxWidth * (0.2 + 0.6 * (0.5 + 0.5 * math.sin(t * math.pi * 2)));
            final y = cons.maxHeight * (0.5 + 0.1 * math.cos(t * math.pi * 2));
            return Positioned(
              left: x - 18,
              top: y - 26,
              child: Transform.rotate(
                angle: math.sin(t * math.pi * 2) * 0.4,
                child: CardView(card: t < 0.5 ? const PlayingCard(Suit.hearts, 14) : null, back: back, width: 36),
              ),
            );
          },
        ),
      ]);
    });
  }
}

/// Card back preview that slowly turns over and back.
class _FlipPreview extends StatefulWidget {
  final CardBackDef back;
  const _FlipPreview({required this.back});
  @override
  State<_FlipPreview> createState() => _FlipPreviewState();
}

class _FlipPreviewState extends State<_FlipPreview> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black26,
      child: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final a = _c.value * math.pi * 2;
            final showFace = math.cos(a) < 0;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.002)
                ..rotateY(a),
              child: showFace
                  ? Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.rotationY(math.pi),
                      child: CardView(card: const PlayingCard(Suit.spades, 14), back: widget.back, width: 74),
                    )
                  : CardView(back: widget.back, width: 74),
            );
          },
        ),
      ),
    );
  }
}

class RemoteContentDefaults {
  static final CardBackDef back = RemoteContent.builtIn().backs.first;
}
