import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';

class CardPose {
  final Offset pos; // centre
  final double angle;
  final double scale;
  final bool faceUp;
  final double opacity;
  const CardPose(this.pos, {this.angle = 0, this.scale = 1, this.faceUp = false, this.opacity = 1});

  CardPose copyWithOpacity(double o) => CardPose(pos, angle: angle, scale: scale, faceUp: faceUp, opacity: o);

  bool near(CardPose o) =>
      (pos - o.pos).distanceSquared < 0.25 &&
      (angle - o.angle).abs() < 0.0005 &&
      (scale - o.scale).abs() < 0.0005 &&
      faceUp == o.faceUp &&
      (opacity - o.opacity).abs() < 0.001;
}

/// Motion style for a transition.
class CardMotion {
  final int durationMs;
  final int delayMs;
  final double arc; // lateral bezier bulge as a fraction of the distance
  final double spin; // extra rotation (radians) during flight
  final Curve curve;
  final Curve scaleCurve;
  const CardMotion({
    this.durationMs = 420,
    this.delayMs = 0,
    this.arc = 0.18,
    this.spin = 0,
    this.curve = Curves.easeOutCubic,
    this.scaleCurve = Curves.easeOutCubic,
  });
  static const instant = CardMotion(durationMs: 0);
}

/// A card that flies smoothly between poses along a curved path with
/// rotation, flip, lift and dynamic shadow. Nothing ever pops.
class AnimatedCard extends StatefulWidget {
  final CardPose pose;
  final CardMotion motion;
  final Size size;
  final Widget face;
  final Widget back;
  final bool glow;
  final bool selected;
  final bool dim;
  final Offset drag;
  final bool lite;
  final VoidCallback? onTap;
  final GestureDragUpdateCallback? onPanUpdate;
  final GestureDragEndCallback? onPanEnd;
  final GestureDragStartCallback? onPanStart;
  const AnimatedCard({
    super.key,
    required this.pose,
    required this.motion,
    required this.size,
    required this.face,
    required this.back,
    this.glow = false,
    this.selected = false,
    this.dim = false,
    this.drag = Offset.zero,
    this.lite = false,
    this.onTap,
    this.onPanUpdate,
    this.onPanEnd,
    this.onPanStart,
  });

  @override
  State<AnimatedCard> createState() => _AnimatedCardState();
}

class _AnimatedCardState extends State<AnimatedCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  late CardPose _from = widget.pose;
  late CardPose _to = widget.pose;
  CardMotion _motion = CardMotion.instant;

  @override
  void didUpdateWidget(AnimatedCard old) {
    super.didUpdateWidget(old);
    final released = old.drag != Offset.zero && widget.drag == Offset.zero;
    if (!widget.pose.near(_to) || released) {
      final cur = _current();
      _from = released
          ? CardPose(cur.pos + old.drag, angle: cur.angle, scale: cur.scale, faceUp: cur.faceUp, opacity: cur.opacity)
          : cur;
      _to = widget.pose;
      _motion = widget.pose.near(cur) && released
          ? const CardMotion(durationMs: 320, arc: 0, curve: Curves.easeOutBack)
          : widget.motion;
      final total = _motion.durationMs + _motion.delayMs;
      if (total <= 0) {
        _from = _to;
        _c.value = 1;
      } else {
        _c.duration = Duration(milliseconds: total);
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double get _t {
    final total = _motion.durationMs + _motion.delayMs;
    if (total <= 0 || !_c.isAnimating && _c.value == 0 && _from == _to) return 1;
    final raw = _c.value * total;
    final local = ((raw - _motion.delayMs) / math.max(1, _motion.durationMs)).clamp(0.0, 1.0);
    return local;
  }

  CardPose _current() {
    final lt = _t;
    final t = _motion.curve.transform(lt);
    final p0 = _from.pos, p2 = _to.pos;
    final mid = Offset.lerp(p0, p2, 0.5)!;
    final d = p2 - p0;
    final normal = Offset(-d.dy, d.dx);
    final ctrl = mid + normal * _motion.arc;
    final a = Offset.lerp(p0, ctrl, t)!, b = Offset.lerp(ctrl, p2, t)!;
    final pos = Offset.lerp(a, b, t)!;
    final st = _motion.scaleCurve.transform(lt);
    return CardPose(
      pos,
      angle: _from.angle + (_to.angle - _from.angle) * t + _motion.spin * (1 - t) * (lt < 1 ? 1 : 0),
      scale: _from.scale + (_to.scale - _from.scale) * st,
      faceUp: lt < 0.5 ? _from.faceUp : _to.faceUp,
      opacity: (_from.opacity + (_to.opacity - _from.opacity) * t).clamp(0.0, 1.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.size.width, h = widget.size.height;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final lt = _t;
        final p = _current();
        final flying = (lt > 0 && lt < 1) ? math.sin(lt * math.pi) : 0.0;
        final flipping = _from.faceUp != _to.faceUp && lt > 0 && lt < 1;
        final sx = flipping ? (math.cos(lt * math.pi)).abs().clamp(0.02, 1.0) : 1.0;
        final lift = flying * 0.12 + (widget.selected ? 0.06 : 0);
        final scale = p.scale * (1 + lift);
        final pos = p.pos + widget.drag;
        if (p.opacity <= 0.01) return const SizedBox.shrink();
        final elev = widget.selected || widget.drag != Offset.zero ? 1.0 : flying;
        Widget card = DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(w * 0.09),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.42 - elev * 0.08),
                blurRadius: widget.lite ? 4 : 5 + elev * 16,
                offset: Offset(2 + elev * 6, 3 + elev * 14),
              ),
              if (widget.glow || widget.selected)
                BoxShadow(
                  color: AppColors.goldLight.withValues(alpha: widget.selected ? 0.85 : 0.6),
                  blurRadius: widget.selected ? 22 : 16,
                  spreadRadius: widget.selected ? 2 : 1,
                ),
            ],
          ),
          child: Stack(fit: StackFit.expand, children: [
            p.faceUp ? widget.face : widget.back,
            if (widget.dim)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(w * 0.09),
                ),
              ),
            if (widget.glow && !widget.dim) _GlowBorder(radius: w * 0.09, lite: widget.lite),
          ]),
        );
        if (p.opacity < 1) card = Opacity(opacity: p.opacity, child: card);
        if (widget.onTap != null || widget.onPanUpdate != null) {
          card = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onPanStart: widget.onPanStart,
            onPanUpdate: widget.onPanUpdate,
            onPanEnd: widget.onPanEnd,
            child: card,
          );
        } else {
          card = IgnorePointer(child: card);
        }
        return Positioned(
          left: pos.dx - w / 2,
          top: pos.dy - h / 2,
          width: w,
          height: h,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..rotateZ(p.angle)
              ..scaleByDouble(scale * sx, scale, 1, 1),
            child: card,
          ),
        );
      },
    );
  }
}

class _GlowBorder extends StatefulWidget {
  final double radius;
  final bool lite;
  const _GlowBorder({required this.radius, required this.lite});
  @override
  State<_GlowBorder> createState() => _GlowBorderState();
}

class _GlowBorderState extends State<_GlowBorder> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.45 + _c.value * 0.55), width: 2.4),
          ),
        ),
      ),
    );
  }
}
