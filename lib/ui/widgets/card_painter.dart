import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../backend/remote_models.dart';
import '../../engine/cards.dart';

const _red = Color(0xFFC21F32);
const _black = Color(0xFF15181C);

/// Suit glyphs drawn as vector paths (crisp at any size, no font dependency).
Path suitPath(Suit s, Rect r) {
  final p = Path();
  final w = r.width, h = r.height, x = r.left, y = r.top;
  switch (s) {
    case Suit.hearts:
      p.moveTo(x + w * 0.5, y + h * 0.95);
      p.cubicTo(x + w * 0.1, y + h * 0.62, x - w * 0.05, y + h * 0.3, x + w * 0.22, y + h * 0.1);
      p.cubicTo(x + w * 0.38, y - h * 0.02, x + w * 0.5, y + h * 0.12, x + w * 0.5, y + h * 0.25);
      p.cubicTo(x + w * 0.5, y + h * 0.12, x + w * 0.62, y - h * 0.02, x + w * 0.78, y + h * 0.1);
      p.cubicTo(x + w * 1.05, y + h * 0.3, x + w * 0.9, y + h * 0.62, x + w * 0.5, y + h * 0.95);
      p.close();
    case Suit.diamonds:
      p.moveTo(x + w * 0.5, y);
      p.quadraticBezierTo(x + w * 0.72, y + h * 0.3, x + w * 0.95, y + h * 0.5);
      p.quadraticBezierTo(x + w * 0.72, y + h * 0.7, x + w * 0.5, y + h);
      p.quadraticBezierTo(x + w * 0.28, y + h * 0.7, x + w * 0.05, y + h * 0.5);
      p.quadraticBezierTo(x + w * 0.28, y + h * 0.3, x + w * 0.5, y);
      p.close();
    case Suit.spades:
      p.moveTo(x + w * 0.5, y);
      p.cubicTo(x + w * 0.62, y + h * 0.18, x + w * 1.02, y + h * 0.36, x + w * 0.94, y + h * 0.6);
      p.cubicTo(x + w * 0.88, y + h * 0.78, x + w * 0.64, y + h * 0.8, x + w * 0.53, y + h * 0.66);
      p.quadraticBezierTo(x + w * 0.56, y + h * 0.86, x + w * 0.7, y + h);
      p.lineTo(x + w * 0.3, y + h);
      p.quadraticBezierTo(x + w * 0.44, y + h * 0.86, x + w * 0.47, y + h * 0.66);
      p.cubicTo(x + w * 0.36, y + h * 0.8, x + w * 0.12, y + h * 0.78, x + w * 0.06, y + h * 0.6);
      p.cubicTo(x - w * 0.02, y + h * 0.36, x + w * 0.38, y + h * 0.18, x + w * 0.5, y);
      p.close();
    case Suit.clubs:
      final rr = w * 0.215;
      p.addOval(Rect.fromCircle(center: Offset(x + w * 0.5, y + h * 0.25), radius: rr));
      p.addOval(Rect.fromCircle(center: Offset(x + w * 0.25, y + h * 0.56), radius: rr));
      p.addOval(Rect.fromCircle(center: Offset(x + w * 0.75, y + h * 0.56), radius: rr));
      p.addRect(Rect.fromLTWH(x + w * 0.4, y + h * 0.3, w * 0.2, h * 0.3));
      final stem = Path()
        ..moveTo(x + w * 0.47, y + h * 0.55)
        ..quadraticBezierTo(x + w * 0.45, y + h * 0.85, x + w * 0.3, y + h)
        ..lineTo(x + w * 0.7, y + h)
        ..quadraticBezierTo(x + w * 0.55, y + h * 0.85, x + w * 0.53, y + h * 0.55)
        ..close();
      p.addPath(stem, Offset.zero);
  }
  return p;
}

Color suitColor(Suit s) => s.isRed ? _red : _black;

void paintSuit(Canvas c, Suit s, Rect r, {Color? color, bool shine = true}) {
  final path = suitPath(s, r);
  final base = color ?? suitColor(s);
  c.drawPath(
    path,
    Paint()
      ..shader = LinearGradient(
        colors: [Color.lerp(base, Colors.white, 0.18)!, base, Color.lerp(base, Colors.black, 0.25)!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(r),
  );
}

class SuitIcon extends StatelessWidget {
  final Suit suit;
  final double size;
  final Color? color;
  const SuitIcon(this.suit, {super.key, this.size = 20, this.color});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _SuitIconPainter(suit, color));
}

class _SuitIconPainter extends CustomPainter {
  final Suit suit;
  final Color? color;
  _SuitIconPainter(this.suit, this.color);
  @override
  void paint(Canvas canvas, Size size) => paintSuit(canvas, suit, Offset.zero & size, color: color);
  @override
  bool shouldRepaint(_SuitIconPainter o) => o.suit != suit || o.color != color;
}

final Map<String, TextPainter> _tpCache = {};
TextPainter _text(String s, double size, Color color, {FontWeight weight = FontWeight.w800}) {
  final key = '$s|${size.toStringAsFixed(1)}|${color.toARGB32()}|${weight.value}';
  return _tpCache.putIfAbsent(key, () {
    if (_tpCache.length > 600) _tpCache.clear();
    return TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: 'Vazirmatn', fontSize: size, color: color, fontWeight: weight, height: 1.0)),
      textDirection: TextDirection.ltr,
    )..layout();
  });
}

/// Face of a playing card. Large, high-contrast corner indices for 5" phones.
class CardFacePainter extends CustomPainter {
  final PlayingCard card;
  CardFacePainter(this.card);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rr = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(w * 0.09));
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFFEF8), Color(0xFFF7EEDA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );
    canvas.drawRRect(rr.deflate(w * 0.035), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.012
      ..color = const Color(0x55B08D3A));
    canvas.drawRRect(rr, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x66000000));

    final color = suitColor(card.suit);
    // corner index (top-left and rotated bottom-right)
    void corner() {
      final rankSize = card.rank == 10 ? h * 0.2 : h * 0.235;
      final tp = _text(card.rankLabel, rankSize, color, weight: FontWeight.w900);
      final cx = w * 0.2;
      tp.paint(canvas, Offset(cx - tp.width / 2, h * 0.035));
      final s = w * 0.22;
      paintSuit(canvas, card.suit, Rect.fromCenter(center: Offset(cx, h * 0.035 + rankSize + s * 0.45), width: s, height: s));
    }

    corner();
    canvas.save();
    canvas.translate(w, h);
    canvas.rotate(math.pi);
    corner();
    canvas.restore();

    final center = Offset(w * 0.56, h * 0.55);
    if (card.rank >= 11 && card.rank <= 13) {
      _court(canvas, size, center, color);
    } else if (card.rank == 14) {
      // Ace: big suit with a golden halo
      final halo = w * 0.36;
      canvas.drawCircle(center, halo, Paint()
        ..shader = RadialGradient(colors: [const Color(0x55F6DE94), const Color(0x00F6DE94)]).createShader(Rect.fromCircle(center: center, radius: halo)));
      canvas.drawCircle(center, halo * 0.92, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.012
        ..color = const Color(0x99C9A13B));
      final s = w * 0.5;
      paintSuit(canvas, card.suit, Rect.fromCenter(center: center, width: s, height: s));
    } else {
      final s = w * 0.44;
      paintSuit(canvas, card.suit, Rect.fromCenter(center: center, width: s, height: s));
    }
  }

  void _court(Canvas canvas, Size size, Offset center, Color color) {
    final w = size.width, h = size.height;
    final r = Rect.fromCenter(center: center, width: w * 0.5, height: h * 0.56);
    final rr = RRect.fromRectAndRadius(r, Radius.circular(w * 0.05));
    final royal = card.suit.isRed ? const Color(0xFF8E1424) : const Color(0xFF1C2E5C);
    canvas.drawRRect(rr, Paint()
      ..shader = LinearGradient(
        colors: [Color.lerp(royal, Colors.white, 0.15)!, royal],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(r));
    canvas.drawRRect(rr.deflate(w * 0.018), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.014
      ..color = const Color(0xFFE7C15A));
    // crown
    final cw = r.width * 0.62, ch = r.height * 0.2;
    final cTop = r.top + r.height * 0.1;
    final cl = r.center.dx - cw / 2;
    final crown = Path()
      ..moveTo(cl, cTop + ch)
      ..lineTo(cl, cTop + ch * 0.3)
      ..lineTo(cl + cw * 0.25, cTop + ch * 0.65)
      ..lineTo(cl + cw * 0.5, cTop)
      ..lineTo(cl + cw * 0.75, cTop + ch * 0.65)
      ..lineTo(cl + cw, cTop + ch * 0.3)
      ..lineTo(cl + cw, cTop + ch)
      ..close();
    canvas.drawPath(crown, Paint()..color = const Color(0xFFF2CF63));
    final letter = {11: 'J', 12: 'Q', 13: 'K'}[card.rank]!;
    final tp = _text(letter, h * 0.2, const Color(0xFFFFF2CC), weight: FontWeight.w900);
    tp.paint(canvas, Offset(r.center.dx - tp.width / 2, r.top + r.height * 0.33));
    final s = r.width * 0.32;
    paintSuit(canvas, card.suit, Rect.fromCenter(center: Offset(r.center.dx, r.bottom - s * 0.75), width: s, height: s),
        color: const Color(0xFFF2CF63));
  }

  @override
  bool shouldRepaint(CardFacePainter o) => o.card != card;
}

/// Server-themable card back.
class CardBackPainter extends CustomPainter {
  final CardBackDef back;
  CardBackPainter(this.back);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(w * 0.09));
    canvas.drawRRect(rr, Paint()..color = const Color(0xFFFFF8EA));
    final inner = rr.deflate(w * 0.05);
    canvas.drawRRect(inner, Paint()
      ..shader = RadialGradient(colors: [back.c1, back.c2], radius: 0.95).createShader(inner.outerRect));
    canvas.save();
    canvas.clipRRect(inner);
    final accent = back.accent.withValues(alpha: 0.42);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.012
      ..color = accent;
    switch (back.pattern) {
      case 'lattice':
        final step = w * 0.16;
        for (var x = -h; x < w + h; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x + h, h), line);
          canvas.drawLine(Offset(x + h, 0), Offset(x, h), line);
        }
      case 'star':
        final step = w * 0.3;
        for (var y = step / 2; y < h; y += step) {
          for (var x = step / 2; x < w; x += step) {
            _star(canvas, Offset(x, y), step * 0.32, accent);
          }
        }
      case 'plain':
        break;
      default: // arabesque
        for (var i = 1; i < 7; i++) {
          canvas.drawCircle(Offset(w / 2, h / 2), w * 0.09 * i, line);
        }
        for (var k = 0; k < 12; k++) {
          final a = k * math.pi / 6;
          canvas.drawLine(Offset(w / 2, h / 2), Offset(w / 2 + math.cos(a) * h, h / 2 + math.sin(a) * h), line..strokeWidth = w * 0.006);
        }
    }
    canvas.restore();
    // medallion
    final c = Offset(w / 2, h / 2);
    _star(canvas, c, w * 0.26, back.accent);
    canvas.drawCircle(c, w * 0.15, Paint()..color = back.c2);
    canvas.drawCircle(c, w * 0.15, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.02
      ..color = back.accent);
    paintSuit(canvas, Suit.spades, Rect.fromCenter(center: c, width: w * 0.16, height: w * 0.16), color: back.accent);
    canvas.drawRRect(inner, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.018
      ..color = back.accent);
  }

  void _star(Canvas canvas, Offset c, double r, Color color) {
    final p = Path();
    for (var i = 0; i < 16; i++) {
      final rad = i.isEven ? r : r * 0.55;
      final a = i * math.pi / 8 - math.pi / 2;
      final pt = Offset(c.dx + math.cos(a) * rad, c.dy + math.sin(a) * rad);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(CardBackPainter o) => o.back.id != back.id;
}

/// A static card widget (face or back) — used in menus, shop previews, dialogs.
class CardView extends StatelessWidget {
  final PlayingCard? card; // null → back
  final CardBackDef back;
  final double width;
  const CardView({super.key, this.card, required this.back, this.width = 70});
  @override
  Widget build(BuildContext context) {
    final h = width / 0.7;
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.09),
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(2, 4))],
      ),
      child: RepaintBoundary(
        child: CustomPaint(painter: card == null ? CardBackPainter(back) : CardFacePainter(card!)),
      ),
    );
  }
}
