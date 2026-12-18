import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../backend/remote_models.dart';
import '../backend/supabase_service.dart';
import '../core/nav.dart';
import '../core/persian.dart';
import '../core/theme.dart';
import '../ui/widgets/lux.dart';

class HouseAdCard extends StatelessWidget {
  final HouseAd ad;
  final VoidCallback? onTap;
  const HouseAdCard({super.key, required this.ad, this.onTap});
  @override
  Widget build(BuildContext context) {
    return GoldFrame(
      width: 440,
      color: ad.color,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 90,
              height: 90,
              child: ad.imageUrl == null
                  ? _adArt()
                  : Image.network(ad.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _adArt()),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(6)),
                    child: const Text('تبلیغ', style: TextStyle(fontSize: 10, color: AppColors.goldLight)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(ad.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                ]),
                const SizedBox(height: 6),
                Text(ad.text, style: const TextStyle(fontSize: 13, color: AppColors.cream)),
                if (ad.link != null) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: GoldButton(label: ad.cta ?? 'مشاهده', small: true, onTap: onTap),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _adArt() => Container(
        decoration: const BoxDecoration(gradient: AppColors.goldGradient),
        child: const Center(child: Text('♠', style: TextStyle(fontSize: 52, color: AppColors.emeraldDeep))),
      );
}

Future<void> showHouseAdDialog(BuildContext context, HouseAd ad) {
  return showLuxDialog(
    context,
    Stack(clipBehavior: Clip.none, children: [
      HouseAdCard(
        ad: ad,
        onTap: () {
          unawaited(SupabaseService.instance.logAdEvent(ad.id, 'click'));
          Navigator.of(context, rootNavigator: true).pop();
          openLink(ad.link);
        },
      ),
      PositionedDirectional(
        top: -10,
        start: -10,
        child: _CloseButton(onTap: () => Navigator.of(context, rootNavigator: true).pop()),
      ),
    ]),
  );
}

class _CloseButton extends StatelessWidget {
  final VoidCallback onTap;
  const _CloseButton({required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.goldGradient),
          child: const Icon(Icons.close_rounded, color: AppColors.emeraldDeep, size: 20),
        ),
      );
}

/// Simulated rewarded ad for the house network: 5 second sponsored card.
Future<bool> showRewardedHouseAd(BuildContext context, HouseAd? ad) async {
  final r = await showLuxDialog<bool>(context, _RewardedHouse(ad: ad), dismissible: false);
  return r ?? false;
}

class _RewardedHouse extends StatefulWidget {
  final HouseAd? ad;
  const _RewardedHouse({this.ad});
  @override
  State<_RewardedHouse> createState() => _RewardedHouseState();
}

class _RewardedHouseState extends State<_RewardedHouse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 5))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.ad ??
        const HouseAd(id: 'sponsor', kind: 'banner', title: 'حامی بازی', text: 'با تماشای تبلیغ، از ساخت حکم حمایت می‌کنید. سپاس!');
    return Column(mainAxisSize: MainAxisSize.min, children: [
      HouseAdCard(ad: ad, onTap: () => openLink(ad.link)),
      const SizedBox(height: 14),
      AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final left = (5 - _c.value * 5).ceil();
          final done = _c.isCompleted;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: done
                ? GoldButton(key: const ValueKey('ok'), label: 'دریافت جایزه 🎁', onTap: () => Navigator.of(context).pop(true))
                    .animate()
                    .shimmer(duration: 1200.ms)
                : Row(key: const ValueKey('wait'), mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(value: _c.value, strokeWidth: 3, color: AppColors.gold, backgroundColor: Colors.white12),
                    ),
                    const SizedBox(width: 10),
                    Text('${fa(left)} ثانیه تا جایزه...', style: const TextStyle(color: AppColors.goldLight)),
                    const SizedBox(width: 16),
                    TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('انصراف', style: TextStyle(color: AppColors.muted))),
                  ]),
          );
        },
      ),
    ]);
  }
}

