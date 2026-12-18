import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/persian.dart';
import '../../core/theme.dart';
import '../../game/table_view.dart';

/// Hand-drawn character avatar with expressions (code-animated, no assets).
class FacePainter extends CustomPainter {
  final int seat;
  final Mood mood;
  final double blink; // 0 open .. 1 closed
  final double bob; // thinking eye drift
  final bool human;
  FacePainter({required this.seat, required this.mood, required this.blink, required this.bob, required this.human});

  static const _skins = [Color(0xFFE9C29B), Color(0xFFD9A77F), Color(0xFFF0CDA8), Color(0xFFE3B48C)];
  static const _hair = [Color(0xFF2B1B10), Color(0xFF1A1A1A), Color(0xFF5A3420), Color(0xFF3A1F12)];
  static const _bg = [Color(0xFF1C6B4E), Color(0xFF8E2433), Color(0xFF1C6B4E), Color(0xFF8E2433)];

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    canvas.drawCircle(c, r, Paint()
      ..shader = RadialGradient(colors: [Color.lerp(_bg[seat], Colors.white, 0.2)!, _bg[seat]]).createShader(Offset.zero & size));
    canvas.save();
    canvas.clipPath(Path()..addOval(Offset.zero & size));
    // shoulders
    canvas.drawOval(Rect.fromCenter(center: Offset(r, r * 2.05), width: r * 1.7, height: r * 1.1),
        Paint()..color = human ? const Color(0xFF0E3B2C) : (seat.isOdd ? const Color(0xFF3B0A12) : const Color(0xFF0B2E22)));
    canvas.drawPath(
        Path()
          ..moveTo(r * 0.75, r * 1.55)
          ..lineTo(r, r * 1.85)
          ..lineTo(r * 1.25, r * 1.55),
        Paint()
          ..color = AppColors.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.06);
    final skin = _skins[seat];
    final headC = Offset(r, r * 0.98);
    final hr = r * 0.52;
    // hair back (female seat 3 long hair)
    if (seat == 3) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(r, r * 1.12), width: hr * 2.3, height: hr * 2.4), Radius.circular(hr)),
          Paint()..color = _hair[seat]);
    }
    canvas.drawOval(Rect.fromCenter(center: headC, width: hr * 1.9, height: hr * 2.1), Paint()..color = skin);
    // hair top
    final hairPaint = Paint()..color = _hair[seat];
    canvas.drawArc(Rect.fromCenter(center: headC.translate(0, -hr * 0.15), width: hr * 2.0, height: hr * 1.9), math.pi, math.pi, true, hairPaint);
    if (seat == 1) {
      // beard
      canvas.drawArc(Rect.fromCenter(center: headC.translate(0, hr * 0.35), width: hr * 1.7, height: hr * 1.5), 0.1, math.pi - 0.2, false,
          Paint()
            ..color = _hair[seat]
            ..style = PaintingStyle.stroke
            ..strokeWidth = hr * 0.28);
    }
    if (seat == 3) {
      // scarf (rusari)
      canvas.drawArc(Rect.fromCenter(center: headC.translate(0, -hr * 0.1), width: hr * 2.35, height: hr * 2.35), math.pi * 1.02, math.pi * 0.96, false,
          Paint()
            ..color = const Color(0xFFB8860B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = hr * 0.32);
    }
    // eyes
    final eyeY = headC.dy + hr * 0.05;
    final dx = mood == Mood.thinking ? hr * 0.12 * math.sin(bob * math.pi * 2) : 0.0;
    final dy = mood == Mood.thinking ? -hr * 0.1 : 0.0;
    final eyeH = hr * 0.2 * (1 - blink * 0.9);
    final eyeP = Paint()..color = const Color(0xFF1B1209);
    for (final sx in [-1, 1]) {
      final ec = Offset(headC.dx + sx * hr * 0.38 + dx, eyeY + dy);
      if (mood == Mood.happy) {
        canvas.drawArc(Rect.fromCenter(center: ec, width: hr * 0.3, height: hr * 0.24), math.pi, math.pi, false,
            Paint()
              ..color = const Color(0xFF1B1209)
              ..style = PaintingStyle.stroke
              ..strokeWidth = hr * 0.08
              ..strokeCap = StrokeCap.round);
      } else {
        canvas.drawOval(Rect.fromCenter(center: ec, width: hr * 0.18, height: eyeH), eyeP);
      }
      // brows
      final browTilt = mood == Mood.sad ? sx * hr * 0.08 : (mood == Mood.thinking && sx == 1 ? -hr * 0.08 : 0.0);
      canvas.drawLine(
        Offset(ec.dx - hr * 0.16, eyeY - hr * 0.26 - (mood == Mood.sad ? -browTilt : 0)),
        Offset(ec.dx + hr * 0.16, eyeY - hr * 0.26 + browTilt),
        Paint()
          ..color = _hair[seat]
          ..strokeWidth = hr * 0.08
          ..strokeCap = StrokeCap.round,
      );
    }
    // mouth
    final mc = Offset(headC.dx, headC.dy + hr * 0.52);
    final mouth = Paint()
      ..color = const Color(0xFF7A2E22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = hr * 0.09
      ..strokeCap = StrokeCap.round;
    switch (mood) {
      case Mood.happy:
        canvas.drawArc(Rect.fromCenter(center: mc.translate(0, -hr * 0.1), width: hr * 0.7, height: hr * 0.45), 0.15, math.pi - 0.3, false, mouth);
      case Mood.sad:
        canvas.drawArc(Rect.fromCenter(center: mc.translate(0, hr * 0.12), width: hr * 0.55, height: hr * 0.35), math.pi + 0.3, math.pi - 0.6, false, mouth);
      case Mood.thinking:
        canvas.drawCircle(mc.translate(hr * 0.12, 0), hr * 0.07, Paint()..color = const Color(0xFF7A2E22));
      case Mood.neutral:
        canvas.drawArc(Rect.fromCenter(center: mc.translate(0, -hr * 0.05), width: hr * 0.5, height: hr * 0.2), 0.3, math.pi - 0.6, false, mouth);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FacePainter o) => o.mood != mood || o.blink != blink || o.bob != bob || o.seat != seat;
}

class SeatAvatar extends StatefulWidget {
  final int seat;
  final String name;
  final bool isHakem;
  final Mood mood;
  final Emote? emote;
  final bool isTurn;
  final int turnStartMs;
  final int turnMs;
  final bool human;
  final double size;
  final int tricks;
  final bool lite;
  final Alignment bubbleDir; // where the emote bubble appears
  const SeatAvatar({
    super.key,
    required this.seat,
    required this.name,
    required this.isHakem,
    required this.mood,
    required this.emote,
    required this.isTurn,
    required this.turnStartMs,
    required this.turnMs,
    required this.human,
    this.size = 62,
    this.tricks = 0,
    this.lite = false,
    this.bubbleDir = Alignment.bottomCenter,
  });

  @override
  State<SeatAvatar> createState() => _SeatAvatarState();
}

class _SeatAvatarState extends State<SeatAvatar> with TickerProviderStateMixin {
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat();
  late final AnimationController _ring = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();

  @override
  void dispose() {
    _idle.dispose();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s + 40,
      height: s + 46,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        // turn ring + face
        Positioned(
          top: 12,
          child: AnimatedBuilder(
            animation: Listenable.merge([_idle, _ring]),
            builder: (_, __) {
              final t = _idle.value;
              final blink = (t > 0.92 && t < 0.97) ? math.sin((t - 0.92) / 0.05 * math.pi) : 0.0;
              double progress = 0;
              if (widget.isTurn && widget.turnMs > 0) {
                final el = DateTime.now().millisecondsSinceEpoch - widget.turnStartMs;
                progress = (el / widget.turnMs).clamp(0.0, 1.0);
              }
              final pulse = widget.isTurn ? (0.5 + 0.5 * math.sin(_ring.value * math.pi * 2)) : 0.0;
              return SizedBox(
                width: s + 12,
                height: s + 12,
                child: CustomPaint(
                  painter: _RingPainter(active: widget.isTurn, progress: progress, pulse: pulse, lite: widget.lite),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: CustomPaint(
                      painter: FacePainter(seat: widget.seat, mood: widget.mood, blink: blink, bob: t * 3 % 1, human: widget.human),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // crown
        Positioned(
          top: -8,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
            child: widget.isHakem
                ? const _Crown(key: ValueKey('crown'))
                    .animate(key: const ValueKey('crownfx'))
                    .moveY(begin: -40, end: 0, duration: 700.ms, curve: Curves.bounceOut)
                    .then()
                    .shimmer(duration: 1600.ms, color: Colors.white70)
                : const SizedBox(key: ValueKey('none'), width: 1, height: 1),
          ),
        ),
        // name plate
        Positioned(
          top: s + 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: widget.isTurn ? AppColors.gold : Colors.white12, width: 1),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(widget.name, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              if (widget.tricks > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(color: AppColors.goldDark, borderRadius: BorderRadius.circular(6)),
                  child: Text(fa(widget.tricks), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900)),
                ),
              ],
            ]),
          ),
        ),
        // thinking dots
        if (widget.mood == Mood.thinking)
          Positioned(
            top: 0,
            right: 0,
            child: const _ThinkingDots().animate().fadeIn(duration: 250.ms).scale(begin: const Offset(0.6, 0.6)),
          ),
        // emote bubble
        Positioned.fill(
          child: OverflowBox(
            maxWidth: 220,
            maxHeight: 300,
            alignment: widget.bubbleDir,
            child: Align(
              alignment: widget.bubbleDir,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                transitionBuilder: (c, a) => ScaleTransition(
                  scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn),
                  child: FadeTransition(opacity: a, child: c),
                ),
                child: widget.emote == null
                    ? const SizedBox(key: ValueKey(-1))
                    : Padding(
                        key: ValueKey(widget.emote!.key),
                        padding: EdgeInsets.only(
                          top: widget.bubbleDir.y > 0 ? s + 44 : 0,
                          bottom: widget.bubbleDir.y < 0 ? s + 40 : 0,
                          left: widget.bubbleDir.x > 0 ? s + 30 : 0,
                          right: widget.bubbleDir.x < 0 ? s + 30 : 0,
                        ),
                        child: _Bubble(text: widget.emote!.text),
                      ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  const _Bubble({required this.text});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 4))],
          border: Border.all(color: AppColors.gold, width: 1.5),
        ),
        child: Text(text, style: const TextStyle(color: AppColors.emeraldDeep, fontWeight: FontWeight.w800, fontSize: 13.5)),
      );
}

class _ThinkingDots extends StatefulWidget {
  const _ThinkingDots();
  @override
  State<_ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<_ThinkingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(10)),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final v = math.sin((_c.value - i * 0.18) * math.pi * 2) * 0.5 + 0.5;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: AppColors.emerald.withValues(alpha: 0.3 + v * 0.7), shape: BoxShape.circle),
              );
            }),
          ),
        ),
      );
}

class _Crown extends StatelessWidget {
  const _Crown({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(34, 24), painter: CrownPainter());
}

class CrownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Path()
      ..moveTo(w * 0.05, h * 0.95)
      ..lineTo(0, h * 0.25)
      ..lineTo(w * 0.3, h * 0.58)
      ..lineTo(w * 0.5, 0)
      ..lineTo(w * 0.7, h * 0.58)
      ..lineTo(w, h * 0.25)
      ..lineTo(w * 0.95, h * 0.95)
      ..close();
    canvas.drawShadow(p, Colors.black, 3, false);
    canvas.drawPath(p, Paint()..shader = AppColors.goldGradient.createShader(Offset.zero & size));
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppColors.goldDark);
    for (final x in [0.0, 0.5, 1.0]) {
      canvas.drawCircle(Offset(w * (0.04 + x * 0.92), x == 0.5 ? h * 0.04 : h * 0.26), 2.6, Paint()..color = AppColors.ruby);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RingPainter extends CustomPainter {
  final bool active;
  final double progress;
  final double pulse;
  final bool lite;
  _RingPainter({required this.active, required this.progress, required this.pulse, required this.lite});
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    canvas.drawCircle(c, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = active ? AppColors.gold.withValues(alpha: 0.35) : Colors.white24);
    if (!active) return;
    if (!lite) {
      canvas.drawCircle(c, r + 2, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = AppColors.goldLight.withValues(alpha: 0.18 + pulse * 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    }
    final remain = 1 - progress;
    final color = Color.lerp(AppColors.ruby, AppColors.goldLight, remain.clamp(0, 1))!;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, math.pi * 2 * remain, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round
      ..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter o) => true;
}
