import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';

/// Shared luxury page scaffold with an animated header.
class LuxPage extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget> actions;
  const LuxPage({super.key, required this.title, required this.child, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0, -0.6), radius: 1.3, colors: [AppColors.emerald, AppColors.emeraldDeep, AppColors.ink]),
        ),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(children: [
                InkResponse(
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.gold.withValues(alpha: 0.6))),
                    child: const Icon(Icons.arrow_forward_rounded, color: AppColors.goldLight),
                  ),
                ),
                const SizedBox(width: 12),
                ShaderMask(
                  shaderCallback: (r) => AppColors.goldGradient.createShader(r),
                  child: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
                ),
                const Spacer(),
                ...actions,
              ]).animate().fadeIn(duration: 350.ms).slideX(begin: 0.1, end: 0),
            ),
            Expanded(child: child),
          ]),
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final bool highlight;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.highlight = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          gradient: AppColors.panelGradient,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: highlight ? AppColors.goldLight : AppColors.gold.withValues(alpha: 0.35), width: highlight ? 1.8 : 1),
          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12, offset: Offset(0, 6))],
        ),
        child: child,
      );
}
