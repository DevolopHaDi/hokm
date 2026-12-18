import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../backend/remote_content.dart';
import '../../core/theme.dart';
import '../../engine/cards.dart';
import '../widgets/card_painter.dart';
import 'home_screen.dart';

/// Animated splash: cards fan open, logo shines, then a soft fade to home.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();

  static const _cards = [
    PlayingCard(Suit.clubs, 11),
    PlayingCard(Suit.diamonds, 12),
    PlayingCard(Suit.spades, 14),
    PlayingCard(Suit.hearts, 13),
    PlayingCard(Suit.hearts, 14),
  ];

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 3100), () {
      if (mounted) Navigator.of(context).pushReplacement(LuxRoute(const HomeScreen()));
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final back = RemoteContent.builtIn().backs.first;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(colors: [AppColors.emeraldLight, AppColors.emeraldDeep, AppColors.ink], stops: [0, 0.55, 1], radius: 1.1),
        ),
        child: Center(
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: 260,
              height: 240,
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, __) {
                  return Stack(alignment: Alignment.bottomCenter, children: [
                    for (var i = 0; i < _cards.length; i++) _fanCard(i, back),
                  ]);
                },
              ),
            ),
            const SizedBox(width: 30),
            Column(mainAxisSize: MainAxisSize.min, children: [
              ShaderMask(
                shaderCallback: (r) => AppColors.goldGradient.createShader(r),
                child: const Text('حکم', style: TextStyle(fontSize: 96, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1)),
              )
                  .animate()
                  .fadeIn(delay: 700.ms, duration: 600.ms)
                  .scale(begin: const Offset(0.6, 0.6), curve: Curves.elasticOut, duration: 1200.ms, delay: 700.ms)
                  .then()
                  .shimmer(duration: 1200.ms, color: Colors.white),
              const Text('بازی ورق اصیل ایرانی', style: TextStyle(fontSize: 18, color: AppColors.goldLight, letterSpacing: 1))
                  .animate()
                  .fadeIn(delay: 1400.ms, duration: 700.ms)
                  .slideY(begin: 0.5, end: 0),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _fanCard(int i, back) {
    final n = _cards.length;
    final start = i * 0.08;
    final t = Curves.easeOutBack.transform(((_c.value - start) / 0.55).clamp(0.0, 1.0));
    final flip = ((_c.value - 0.35 - i * 0.06) / 0.25).clamp(0.0, 1.0);
    final angle = (i - (n - 1) / 2) * 0.28 * t;
    final showFace = flip > 0.5;
    final sx = (math.cos(flip * math.pi)).abs().clamp(0.02, 1.0);
    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.identity()
        ..translateByDouble(0, -20.0 * t, 0, 1)
        ..rotateZ(angle),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(sx, 1, 1),
        child: CardView(card: showFace ? _cards[i] : null, back: back, width: 110),
      ),
    );
  }
}
