import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme.dart';
import '../../engine/cards.dart';
import '../widgets/card_painter.dart';

/// Runs a one-shot animation every time [trigger] changes (ignores the first build).
abstract class TriggeredFx extends StatefulWidget {
  final int trigger;
  final Duration duration;
  const TriggeredFx({super.key, required this.trigger, required this.duration});
}

abstract class TriggeredFxState<T extends TriggeredFx> extends State<T> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: widget.duration);
  bool get running => c.isAnimating;

  @override
  void didUpdateWidget(T old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger && widget.trigger > 0) {
      onStart();
      c.forward(from: 0);
    }
  }

  void onStart() {}

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }
}

// ------------------------------------------------------------------ shake
class ShakeFx extends TriggeredFx {
  final Widget child;
  final double amplitude;
  const ShakeFx({super.key, required super.trigger, required this.child, this.amplitude = 7})
      : super(duration: const Duration(milliseconds: 460));
  @override
  State<ShakeFx> createState() => _ShakeFxState();
}

class _ShakeFxState extends TriggeredFxState<ShakeFx> {
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        child: widget.child,
        builder: (_, child) {
          if (!c.isAnimating) return child!;
          final t = c.value;
          final decay = (1 - t) * (1 - t);
          final dx = math.sin(t * math.pi * 14) * widget.amplitude * decay;
          final dy = math.cos(t * math.pi * 11) * widget.amplitude * 0.6 * decay;
          return Transform.translate(offset: Offset(dx, dy), child: child);
        },
      );
}

// ------------------------------------------------------------------ confetti
class _Particle {
  Offset p;
  Offset v;
  double rot;
  double vr;
  final Color color;
  final double size;
  final int shape;
  _Particle(this.p, this.v, this.rot, this.vr, this.color, this.size, this.shape);
}

/// Physics confetti burst. [count] is reduced automatically in lite mode.
class ConfettiFx extends StatefulWidget {
  final int trigger;
  final int count;
  final Offset? origin; // fraction of size, default top-centre fountain
  const ConfettiFx({super.key, required this.trigger, this.count = 150, this.origin});
  @override
  State<ConfettiFx> createState() => _ConfettiFxState();
}

class _ConfettiFxState extends State<ConfettiFx> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final List<_Particle> _ps = [];
  Duration _last = Duration.zero;
  double _age = 0;
  final _rnd = math.Random();
  Size _size = Size.zero;

  static const _colors = [AppColors.gold, AppColors.goldLight, AppColors.ruby, AppColors.turquoise, Colors.white, Color(0xFF2ECC71)];

  @override
  void didUpdateWidget(ConfettiFx old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger && widget.trigger > 0) _burst();
  }

  void _burst() {
    if (_size == Size.zero) return;
    final o = widget.origin;
    for (var i = 0; i < widget.count; i++) {
      final start = o != null
          ? Offset(o.dx * _size.width, o.dy * _size.height)
          : Offset(_size.width * (0.2 + _rnd.nextDouble() * 0.6), _size.height * 0.05);
      final ang = o != null ? _rnd.nextDouble() * math.pi * 2 : math.pi / 2 + (_rnd.nextDouble() - 0.5) * 1.6;
      final speed = o != null ? 250 + _rnd.nextDouble() * 520 : 80 + _rnd.nextDouble() * 260;
      _ps.add(_Particle(
        start,
        Offset(math.cos(ang) * speed, o != null ? math.sin(ang) * speed - 300 : math.sin(ang) * speed),
        _rnd.nextDouble() * 6,
        (_rnd.nextDouble() - 0.5) * 14,
        _colors[_rnd.nextInt(_colors.length)],
        5 + _rnd.nextDouble() * 7,
        _rnd.nextInt(3),
      ));
    }
    _age = 0;
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _tick(Duration d) {
    final dt = _last == Duration.zero ? 0.016 : (d - _last).inMicroseconds / 1e6;
    _last = d;
    _age += dt;
    for (final p in _ps) {
      p.v = Offset(p.v.dx * (1 - 0.9 * dt) + math.sin(_age * 3 + p.rot) * 30 * dt, p.v.dy + 520 * dt);
      p.p += p.v * dt;
      p.rot += p.vr * dt;
    }
    _ps.removeWhere((p) => p.p.dy > _size.height + 40);
    if (_ps.isEmpty || _age > 5) {
      _ps.clear();
      _ticker.stop();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(builder: (_, cons) {
          _size = cons.biggest;
          return CustomPaint(size: _size, painter: _ConfettiPainter(_ps, _age));
        }),
      );
}

class _ConfettiPainter extends CustomPainter {
  final List<_Particle> ps;
  final double age;
  _ConfettiPainter(this.ps, this.age);
  @override
  void paint(Canvas canvas, Size size) {
    final fade = age > 3.8 ? (1 - (age - 3.8) / 1.2).clamp(0.0, 1.0) : 1.0;
    final paint = Paint();
    for (final p in ps) {
      paint.color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(p.p.dx, p.p.dy);
      canvas.rotate(p.rot);
      switch (p.shape) {
        case 0:
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.45 * (0.4 + (math.sin(p.rot * 2)).abs())), paint);
        case 1:
          canvas.drawCircle(Offset.zero, p.size * 0.32, paint);
        default:
          canvas.drawPath(
              Path()
                ..moveTo(0, -p.size * 0.5)
                ..lineTo(p.size * 0.4, p.size * 0.4)
                ..lineTo(-p.size * 0.4, p.size * 0.4)
                ..close(),
              paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ------------------------------------------------------------------ lightning
class LightningFx extends TriggeredFx {
  final Offset target;
  final bool lite;
  const LightningFx({super.key, required super.trigger, required this.target, this.lite = false})
      : super(duration: const Duration(milliseconds: 700));
  @override
  State<LightningFx> createState() => _LightningFxState();
}

class _LightningFxState extends TriggeredFxState<LightningFx> {
  int _seed = 1;
  @override
  void onStart() => _seed = math.Random().nextInt(1 << 20);

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: c,
          builder: (_, __) {
            if (!c.isAnimating) return const SizedBox.expand();
            return CustomPaint(
              size: Size.infinite,
              painter: _BoltPainter(c.value, widget.target, _seed + (c.value * 12).floor(), widget.lite),
            );
          },
        ),
      );
}

class _BoltPainter extends CustomPainter {
  final double t;
  final Offset target;
  final int seed;
  final bool lite;
  _BoltPainter(this.t, this.target, this.seed, this.lite);

  @override
  void paint(Canvas canvas, Size size) {
    // flash
    final flash = t < 0.15 ? (1 - t / 0.15) : 0.0;
    if (flash > 0) {
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFEAF6FF).withValues(alpha: 0.28 * flash));
    }
    final alpha = t < 0.55 ? 1.0 : (1 - (t - 0.55) / 0.45).clamp(0.0, 1.0);
    final rnd = math.Random(seed);
    final start = Offset(target.dx + (rnd.nextDouble() - 0.5) * 160, -10);
    void bolt(Offset a, Offset b, double width, int depth) {
      final pts = <Offset>[a];
      const segs = 10;
      for (var i = 1; i < segs; i++) {
        final f = i / segs;
        final base = Offset.lerp(a, b, f)!;
        final n = Offset(-(b - a).dy, (b - a).dx) / (b - a).distance;
        pts.add(base + n * (rnd.nextDouble() - 0.5) * 46 * (1 - f * 0.5));
      }
      pts.add(b);
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      if (!lite) {
        canvas.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 4
          ..color = const Color(0xFF8FD3FF).withValues(alpha: 0.35 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      }
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: alpha));
      if (depth > 0 && !lite) {
        for (var k = 0; k < 2; k++) {
          final from = pts[3 + rnd.nextInt(5)];
          final to = from + Offset((rnd.nextDouble() - 0.5) * 160, 40 + rnd.nextDouble() * 80);
          bolt(from, to, width * 0.5, depth - 1);
        }
      }
    }

    bolt(start, target, 3.2, 1);
    // impact glow
    final r = 30 + 50 * t;
    canvas.drawCircle(target, r, Paint()
      ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.75 * alpha), const Color(0x008FD3FF)])
          .createShader(Rect.fromCircle(center: target, radius: r)));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ------------------------------------------------------------------ light burst rays
class RaysPainter extends CustomPainter {
  final double rotation;
  final double intensity;
  final Color color;
  final int rays;
  RaysPainter({required this.rotation, required this.intensity, this.color = AppColors.goldLight, this.rays = 14});
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()
      ..shader = RadialGradient(colors: [color.withValues(alpha: 0.65 * intensity), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)));
    final p = Paint()..color = color.withValues(alpha: 0.22 * intensity);
    for (var i = 0; i < rays; i++) {
      final a = rotation + i * math.pi * 2 / rays;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + math.cos(a - 0.08) * r, c.dy + math.sin(a - 0.08) * r)
        ..lineTo(c.dx + math.cos(a + 0.08) * r, c.dy + math.sin(a + 0.08) * r)
        ..close();
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ------------------------------------------------------------------ trump reveal
/// The trump suit appears with a light burst in the centre, then flies to the top bar.
class TrumpRevealFx extends TriggeredFx {
  final Suit? suit;
  final Offset center;
  final Offset target;
  const TrumpRevealFx({super.key, required super.trigger, required this.suit, required this.center, required this.target})
      : super(duration: const Duration(milliseconds: 2000));
  @override
  State<TrumpRevealFx> createState() => _TrumpRevealFxState();
}

class _TrumpRevealFxState extends TriggeredFxState<TrumpRevealFx> {
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: c,
          builder: (_, __) {
            final suit = widget.suit;
            if (!c.isAnimating || suit == null) return const SizedBox.expand();
            final t = c.value;
            final appear = Curves.elasticOut.transform((t / 0.3).clamp(0.0, 1.0));
            final fly = Curves.easeInOutCubic.transform(((t - 0.62) / 0.38).clamp(0.0, 1.0));
            final pos = Offset.lerp(widget.center, widget.target, fly)!;
            final size = 120.0 * (appear * (1 - fly * 0.78));
            final rays = (t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3)).clamp(0.0, 1.0);
            final textOp = t < 0.15 ? 0.0 : (t < 0.6 ? 1.0 : (1 - (t - 0.6) / 0.1).clamp(0.0, 1.0));
            return Stack(children: [
              Positioned(
                left: widget.center.dx - 170,
                top: widget.center.dy - 170,
                width: 340,
                height: 340,
                child: CustomPaint(painter: RaysPainter(rotation: t * 2.4, intensity: rays * appear)),
              ),
              Positioned(
                left: pos.dx - size / 2,
                top: pos.dy - size / 2,
                width: size.clamp(1, 400),
                height: size.clamp(1, 400),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(colors: [Color(0xFFFFFDF2), Color(0xFFF1DFA8)]),
                    border: Border.all(color: AppColors.gold, width: 3),
                    boxShadow: [BoxShadow(color: AppColors.goldLight.withValues(alpha: 0.8), blurRadius: 30)],
                  ),
                  padding: EdgeInsets.all(size * 0.2),
                  child: SuitIcon(suit, size: size * 0.6),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: widget.center.dy + 74,
                child: Opacity(
                  opacity: textOp,
                  child: Center(
                    child: Text(
                      'حکم: ${suit.faName}',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: AppColors.goldLight,
                        shadows: [Shadow(color: Colors.black, blurRadius: 12)],
                      ),
                    ),
                  ),
                ),
              ),
            ]);
          },
        ),
      );
}

// ------------------------------------------------------------------ ace reveal glow
class AceGlowFx extends TriggeredFx {
  final Offset at;
  const AceGlowFx({super.key, required super.trigger, required this.at}) : super(duration: const Duration(milliseconds: 2200));
  @override
  State<AceGlowFx> createState() => _AceGlowFxState();
}

class _AceGlowFxState extends TriggeredFxState<AceGlowFx> {
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: c,
          builder: (_, __) {
            if (!c.isAnimating) return const SizedBox.expand();
            final t = c.value;
            final i = t < 0.25 ? t / 0.25 : (1 - (t - 0.25) / 0.75);
            return Stack(children: [
              // slow-mo dim
              Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: 0.35 * i))),
              Positioned(
                left: widget.at.dx - 150,
                top: widget.at.dy - 150,
                width: 300,
                height: 300,
                child: CustomPaint(painter: RaysPainter(rotation: t * 1.5, intensity: i, rays: 18)),
              ),
            ]);
          },
        ),
      );
}

// ------------------------------------------------------------------ kot
class KotFx extends TriggeredFx {
  final bool forUs;
  final bool lite;
  const KotFx({super.key, required super.trigger, required this.forUs, this.lite = false})
      : super(duration: const Duration(milliseconds: 3300));
  @override
  State<KotFx> createState() => _KotFxState();
}

class _KotFxState extends TriggeredFxState<KotFx> {
  int _confetti = 0;
  @override
  void onStart() {
    Future.delayed(const Duration(milliseconds: 380), () {
      if (mounted) setState(() => _confetti++);
    });
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Stack(children: [
          AnimatedBuilder(
            animation: c,
            builder: (_, __) {
              if (!c.isAnimating) return const SizedBox.expand();
              final t = c.value;
              final fadeIn = (t / 0.08).clamp(0.0, 1.0);
              final fadeOut = t > 0.85 ? (1 - (t - 0.85) / 0.15) : 1.0;
              final op = fadeIn * fadeOut;
              final impact = Curves.elasticOut.transform(((t - 0.05) / 0.35).clamp(0.0, 1.0));
              final scale = 3.2 - 2.2 * impact;
              final shake = t > 0.1 && t < 0.3 ? math.sin(t * 160) * 10 * (0.3 - t) / 0.2 : 0.0;
              final color = widget.forUs ? AppColors.goldLight : const Color(0xFFFF8A80);
              return Opacity(
                opacity: op.clamp(0.0, 1.0),
                child: Stack(children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(colors: [
                          (widget.forUs ? AppColors.emerald : const Color(0xFF4A0A12)).withValues(alpha: 0.75),
                          Colors.black.withValues(alpha: 0.88),
                        ]),
                      ),
                    ),
                  ),
                  if (!widget.lite)
                    Center(
                      child: SizedBox(
                        width: 520,
                        height: 520,
                        child: CustomPaint(painter: RaysPainter(rotation: t * 2, intensity: impact, color: color, rays: 22)),
                      ),
                    ),
                  Center(
                    child: Transform.translate(
                      offset: Offset(shake, 0),
                      child: Transform.scale(
                        scale: scale,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          ShaderMask(
                            shaderCallback: (r) => (widget.forUs
                                    ? AppColors.goldGradient
                                    : const LinearGradient(colors: [Color(0xFFFFCDD2), Color(0xFFE53935), Color(0xFF8E0000)]))
                                .createShader(r),
                            child: const Text(
                              'کُت!',
                              style: TextStyle(fontSize: 120, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1, shadows: [
                                Shadow(color: Colors.black, blurRadius: 24, offset: Offset(0, 6)),
                              ]),
                            ),
                          ),
                          Text(
                            widget.forUs ? '۷ به ۰ — شاهکار!' : 'ای وای! کُت شدیم',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ]),
              );
            },
          ),
          if (widget.forUs) ConfettiFx(trigger: _confetti, count: widget.lite ? 60 : 220, origin: const Offset(0.5, 0.45)),
        ]),
      );
}

// ------------------------------------------------------------------ shuffle riffle
class ShuffleFx extends TriggeredFx {
  final Offset center;
  final Size cardSize;
  final Widget back;
  const ShuffleFx({super.key, required super.trigger, required this.center, required this.cardSize, required this.back})
      : super(duration: const Duration(milliseconds: 1250));
  @override
  State<ShuffleFx> createState() => _ShuffleFxState();
}

class _ShuffleFxState extends TriggeredFxState<ShuffleFx> {
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: c,
          builder: (_, __) {
            if (!c.isAnimating) return const SizedBox.expand();
            final t = c.value;
            final w = widget.cardSize.width, h = widget.cardSize.height;
            final children = <Widget>[];
            // two packets split apart, tilt, then riffle back together (twice)
            for (var k = 0; k < 2; k++) {
              final phase = ((t * 2) - k).clamp(0.0, 1.0);
              if (t * 2 < k || t * 2 > k + 1) continue;
              final split = math.sin(phase * math.pi);
              for (var i = 0; i < 8; i++) {
                final left = i.isEven;
                final dropT = ((phase - 0.45) * 2.2 - i * 0.07).clamp(0.0, 1.0);
                final dx = (left ? -1 : 1) * (w * 0.62) * split * (1 - dropT);
                final rot = (left ? -1 : 1) * 0.22 * split * (1 - dropT);
                children.add(Positioned(
                  left: widget.center.dx - w / 2 + dx,
                  top: widget.center.dy - h / 2 - i * 1.2 - split * 8,
                  width: w,
                  height: h,
                  child: Transform.rotate(angle: rot, child: widget.back),
                ));
              }
            }
            return Stack(children: children);
          },
        ),
      );
}
