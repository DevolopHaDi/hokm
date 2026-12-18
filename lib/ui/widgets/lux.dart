import 'package:flutter/material.dart';

import '../../core/theme.dart';

Future<T?> showLuxDialog<T>(BuildContext context, Widget child, {bool dismissible = true}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'close',
    barrierColor: Colors.black.withValues(alpha: 0.6),
    transitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (_, __, ___) => Center(child: Material(type: MaterialType.transparency, child: child)),
    transitionBuilder: (_, a, __, c) {
      final curved = CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
      return FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(curved), child: c));
    },
  );
}

class GoldFrame extends StatelessWidget {
  final Widget child;
  final double width;
  final Color? color;
  final EdgeInsets padding;
  const GoldFrame({super.key, required this.child, this.width = 420, this.color, this.padding = const EdgeInsets.all(18)});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(2.2),
      decoration: BoxDecoration(
        gradient: AppColors.goldGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.55), blurRadius: 30, offset: const Offset(0, 14))],
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          gradient: color == null
              ? AppColors.panelGradient
              : LinearGradient(colors: [Color.lerp(color, Colors.black, 0.1)!, Color.lerp(color, Colors.black, 0.55)!], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          borderRadius: BorderRadius.circular(22),
        ),
        child: child,
      ),
    );
  }
}

/// Signature luxury button used everywhere.
class GoldButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final bool small;
  final IconData? icon;
  final bool outlined;
  const GoldButton({super.key, required this.label, this.onTap, this.small = false, this.icon, this.outlined = false});
  @override
  State<GoldButton> createState() => _GoldButtonState();
}

class _GoldButtonState extends State<GoldButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final h = widget.small ? 36.0 : 50.0;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.45,
          duration: const Duration(milliseconds: 200),
          child: Container(
            height: h,
            padding: EdgeInsets.symmetric(horizontal: widget.small ? 14 : 24),
            decoration: BoxDecoration(
              gradient: widget.outlined ? null : AppColors.goldGradient,
              color: widget.outlined ? Colors.black.withValues(alpha: 0.25) : null,
              border: widget.outlined ? Border.all(color: AppColors.gold, width: 1.4) : null,
              borderRadius: BorderRadius.circular(h / 2),
              boxShadow: widget.outlined
                  ? null
                  : [
                      BoxShadow(color: AppColors.gold.withValues(alpha: _down ? 0.2 : 0.35), blurRadius: _down ? 6 : 16, offset: const Offset(0, 4)),
                    ],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: widget.small ? 18 : 22, color: widget.outlined ? AppColors.goldLight : AppColors.emeraldDeep),
                const SizedBox(width: 8),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: widget.small ? 13.5 : 17,
                  color: widget.outlined ? AppColors.goldLight : AppColors.emeraldDeep,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
