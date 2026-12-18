import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

/// Internal deep links (hokm://shop etc.) registered by the app at startup.
final Map<String, Widget Function()> internalRoutes = {};

Future<void> openLink(String? link) async {
  if (link == null || link.isEmpty) return;
  if (link.startsWith('hokm://')) {
    final b = internalRoutes[link.substring(7)];
    if (b != null) navKey.currentState?.push(LuxRoute(b()));
    return;
  }
  try {
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
  } catch (_) {}
}
