import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'backend/supabase_service.dart';
import 'core/nav.dart';
import 'core/theme.dart';
import 'monetization/push_service.dart';
import 'services/audio.dart';
import 'services/settings.dart';
import 'services/storage.dart';
import 'ui/screens/shop_screen.dart';
import 'ui/screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await Storage.init();
  // Everything network-related is optional and never blocks the first frame.
  unawaited(SupabaseService.instance.init());
  unawaited(pushService.init());
  internalRoutes['shop'] = () => const ShopScreen();
  runApp(const ProviderScope(child: HokmApp()));
}

class HokmApp extends ConsumerStatefulWidget {
  const HokmApp({super.key});
  @override
  ConsumerState<HokmApp> createState() => _HokmAppState();
}

class _HokmAppState extends ConsumerState<HokmApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final s = ref.read(settingsProvider);
    audio.soundOn = s.sound;
    audio.musicOn = s.music;
    audio.hapticsOn = s.haptics;
    audio.init().then((_) => audio.startMusic());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      audio.stopMusic();
    } else if (state == AppLifecycleState.resumed) {
      if (ref.read(settingsProvider).music) audio.startMusic();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'حکم',
      debugShowCheckedModeBanner: false,
      navigatorKey: navKey,
      theme: buildTheme(),
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const SplashScreen(),
    );
  }
}
