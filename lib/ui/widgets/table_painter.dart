import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../backend/remote_models.dart';

/// Warm-lit felt / Persian-carpet table with a wooden rim and gold inlay.
/// Drawn once (RepaintBoundary) – no per-frame cost.
class TablePainter extends CustomPainter {
  final TableThemeDef theme;
  final bool lite;
  TablePainter(this.theme, {this.lite = false});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final full = Offset.zero & size;
    // room background
    canvas.drawRect(full, Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.3),
        radius: 1.2,
        colors: [Color.lerp(theme.rim, Colors.black, 0.35)!, const Color(0xFF020504)],
      ).createShader(full));

    // rim (stadium shape)
    final rimRect = Rect.fromLTWH(w * 0.015, h * 0.11, w * 0.97, h * 0.86);
    final rim = RRect.fromRectAndRadius(rimRect, Radius.circular(rimRect.height * 0.48));
    canvas.drawRRect(rim.shift(const Offset(0, 10)), Paint()
      ..color = Colors.black.withValues(alpha: 0.6)
      ..maskFilter = lite ? null : const MaskFilter.blur(BlurStyle.normal, 18));
    canvas.drawRRect(rim, Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(theme.rim, Colors.white, 0.22)!, theme.rim, Color.lerp(theme.rim, Colors.black, 0.5)!],
      ).createShader(rimRect));
    // wood grain on rim
    if (!lite) {
      final grain = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black.withValues(alpha: 0.12);
      for (var i = 1; i < 9; i++) {
        canvas.drawRRect(rim.deflate(i * 1.6), grain);
      }
    }
    // gold inlay
    final inlay = rim.deflate(rimRect.height * 0.045);
    canvas.drawRRect(inlay, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..shader = LinearGradient(colors: [theme.accent, Color.lerp(theme.accent, Colors.white, 0.5)!, theme.accent])
          .createShader(rimRect));

    // felt
    final felt = inlay.deflate(5);
    canvas.drawRRect(felt, Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.15),
        radius: 0.95,
        colors: [theme.felt1, Color.lerp(theme.felt1, theme.felt2, 0.55)!, theme.felt2],
        stops: const [0, 0.55, 1],
      ).createShader(felt.outerRect));

    canvas.save();
    canvas.clipRRect(felt);
    _pattern(canvas, felt.outerRect);
    canvas.restore();

    // inner shadow at the felt edge (depth)
    if (!lite) {
      canvas.drawRRect(felt, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18
        ..color = Colors.black.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    }
    // warm overhead lamp
    canvas.drawRect(full, Paint()
      ..blendMode = BlendMode.softLight
      ..shader = RadialGradient(
        center: const Alignment(0, -0.35),
        radius: 0.75,
        colors: [theme.glow.withValues(alpha: 0.55), theme.glow.withValues(alpha: 0)],
      ).createShader(full));
    // vignette
    canvas.drawRect(full, Paint()
      ..shader = RadialGradient(
        radius: 0.95,
        colors: [Colors.transparent, Colors.black.withValues(alpha: 0.55)],
        stops: const [0.6, 1],
      ).createShader(full));
  }

  void _pattern(Canvas canvas, Rect r) {
    final c = r.center;
    final a = theme.accent;
    switch (theme.pattern) {
      case 'carpet':
        _carpet(canvas, r, a);
      case 'stars':
        final p = Paint()..color = a.withValues(alpha: 0.07);
        final step = r.height / 5;
        for (var y = r.top; y < r.bottom + step; y += step) {
          for (var x = r.left; x < r.right + step; x += step) {
            _star8(canvas, Offset(x, y), step * 0.28, p);
          }
        }
        _medallion(canvas, c, r.height * 0.32, a.withValues(alpha: 0.12));
      case 'wood':
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        final rnd = math.Random(4);
        for (var y = r.top; y < r.bottom; y += 7) {
          p.color = Colors.black.withValues(alpha: 0.05 + rnd.nextDouble() * 0.08);
          final path = Path()..moveTo(r.left, y);
          for (var x = r.left; x <= r.right; x += 40) {
            path.lineTo(x, y + math.sin(x / 90 + y / 30) * 3);
          }
          canvas.drawPath(path, p);
        }
      default: // velvet: fine nap + faint medallion
        if (!lite) {
          final p = Paint()
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: 0.018);
          for (var x = r.left - r.height; x < r.right; x += 5) {
            canvas.drawLine(Offset(x, r.top), Offset(x + r.height, r.bottom), p);
          }
        }
        _medallion(canvas, c, r.height * 0.3, a.withValues(alpha: 0.09));
    }
  }

  void _carpet(Canvas canvas, Rect r, Color a) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = a.withValues(alpha: 0.22);
    // borders
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(14.0 + i * 10), Radius.circular(r.height * 0.4)), line);
    }
    // border motifs
    final motif = Paint()..color = a.withValues(alpha: 0.16);
    final inner = r.deflate(24);
    for (var x = inner.left + 60; x < inner.right - 60; x += 34) {
      _diamond(canvas, Offset(x, inner.top + 6), 6, motif);
      _diamond(canvas, Offset(x, inner.bottom - 6), 6, motif);
    }
    // central lozenge medallion (toranj)
    final c = r.center;
    final mw = r.width * 0.26, mh = r.height * 0.36;
    final loz = Path()
      ..moveTo(c.dx, c.dy - mh)
      ..quadraticBezierTo(c.dx + mw * 0.35, c.dy - mh * 0.35, c.dx + mw, c.dy)
      ..quadraticBezierTo(c.dx + mw * 0.35, c.dy + mh * 0.35, c.dx, c.dy + mh)
      ..quadraticBezierTo(c.dx - mw * 0.35, c.dy + mh * 0.35, c.dx - mw, c.dy)
      ..quadraticBezierTo(c.dx - mw * 0.35, c.dy - mh * 0.35, c.dx, c.dy - mh)
      ..close();
    canvas.drawPath(loz, Paint()..color = a.withValues(alpha: 0.08));
    canvas.drawPath(loz, line);
    _medallion(canvas, c, mh * 0.55, a.withValues(alpha: 0.18));
    // corner quarter-medallions (lachak)
    for (final corner in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      canvas.drawCircle(corner, r.height * 0.28, Paint()..color = a.withValues(alpha: 0.06));
      canvas.drawCircle(corner, r.height * 0.28, line);
    }
  }

  void _medallion(Canvas canvas, Offset c, double r, Color color) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color;
    canvas.drawCircle(c, r, p);
    canvas.drawCircle(c, r * 0.78, p);
    for (var k = 0; k < 16; k++) {
      final ang = k * math.pi / 8;
      final petal = Path()
        ..moveTo(c.dx, c.dy)
        ..quadraticBezierTo(
          c.dx + math.cos(ang + 0.2) * r * 0.6,
          c.dy + math.sin(ang + 0.2) * r * 0.6,
          c.dx + math.cos(ang) * r * 0.78,
          c.dy + math.sin(ang) * r * 0.78,
        )
        ..quadraticBezierTo(
          c.dx + math.cos(ang - 0.2) * r * 0.6,
          c.dy + math.sin(ang - 0.2) * r * 0.6,
          c.dx,
          c.dy,
        );
      canvas.drawPath(petal, p);
    }
    _star8(canvas, c, r * 0.25, Paint()..color = color);
  }

  void _star8(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final rad = i.isEven ? r : r * 0.6;
      final a = i * math.pi / 8;
      final pt = Offset(c.dx + math.cos(a) * rad, c.dy + math.sin(a) * rad);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    canvas.drawPath(path, p);
  }

  void _diamond(Canvas canvas, Offset c, double r, Paint p) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - r, c.dy)
        ..close(),
      p,
    );
  }

  @override
  bool shouldRepaint(TablePainter o) => o.theme.id != theme.id || o.lite != lite;
}

/// Table background with a subtle pseudo-3D tilt.
class TableBackground extends StatelessWidget {
  final TableThemeDef theme;
  final bool lite;
  const TableBackground({super.key, required this.theme, this.lite = false});
  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0009)
          ..rotateX(-0.12),
        child: CustomPaint(painter: TablePainter(theme, lite: lite), size: Size.infinite),
      ),
    );
  }
}
