import 'package:flutter/material.dart';

/// Luxury palette: deep emerald + antique gold.
class AppColors {
  static const gold = Color(0xFFD4AF37);
  static const goldLight = Color(0xFFF6DE94);
  static const goldDark = Color(0xFF9C7A1E);
  static const emerald = Color(0xFF0E3B2C);
  static const emeraldDeep = Color(0xFF06201A);
  static const emeraldLight = Color(0xFF1C5C45);
  static const ink = Color(0xFF041210);
  static const cream = Color(0xFFFFF7E6);
  static const ruby = Color(0xFFC62E3A);
  static const turquoise = Color(0xFF2EC4B6);
  static const muted = Color(0xFFB9C7BF);

  static const goldGradient = LinearGradient(
    colors: [Color(0xFFF9E7A8), Color(0xFFD4AF37), Color(0xFF9C7A1E), Color(0xFFE9C766)],
    stops: [0, 0.4, 0.75, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const panelGradient = LinearGradient(
    colors: [Color(0xEE12392C), Color(0xEE071E17)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Vazirmatn',
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.emerald,
      brightness: Brightness.dark,
      primary: AppColors.gold,
      secondary: AppColors.turquoise,
      surface: AppColors.emeraldDeep,
    ),
    scaffoldBackgroundColor: AppColors.ink,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Vazirmatn', bodyColor: AppColors.cream, displayColor: AppColors.cream),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
    }),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.gold : AppColors.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.goldDark.withValues(alpha: 0.6) : Colors.black26),
    ),
    sliderTheme: const SliderThemeData(activeTrackColor: AppColors.gold, thumbColor: AppColors.goldLight),
  );
}

/// Smooth fade + scale route used for every navigation.
class LuxRoute<T> extends PageRouteBuilder<T> {
  LuxRoute(Widget page)
      : super(
          transitionDuration: const Duration(milliseconds: 520),
          reverseTransitionDuration: const Duration(milliseconds: 380),
          pageBuilder: (_, __, ___) => page,
          transitionsBuilder: (_, a, __, child) {
            final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
            return FadeTransition(
              opacity: c,
              child: ScaleTransition(scale: Tween(begin: 1.06, end: 1.0).animate(c), child: child),
            );
          },
        );
}
