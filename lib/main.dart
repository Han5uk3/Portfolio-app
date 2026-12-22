import 'package:flutter/material.dart';

import 'data/enquiries_controller.dart';
import 'push/push_service.dart';
import 'ui/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = EnquiriesController();
  final push = PushService(controller.repo)..onForegroundMessage = controller.refresh;
  runApp(PortfolioApp(controller: controller, push: push));
  // don't block startup on network / firebase
  controller.start();
  push.start();
}

class PortfolioApp extends StatelessWidget {
  PortfolioApp({super.key, required this.controller, required this.push});
  final EnquiriesController controller;
  final PushService push;
  final _navigatorKey = GlobalKey<NavigatorState>();

  static const _accentDark = Color(0xFF6CC9FF); // same blue as the site
  static const _accentLight = Color(0xFF0A6CC2);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Portfolio',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark, // TODO: ThemeMode.system?
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      navigatorKey: _navigatorKey,
      home: AppShell(controller: controller, push: push, navigatorKey: _navigatorKey),
    );
  }

  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    var scheme = ColorScheme.fromSeed(seedColor: dark ? _accentDark : _accentLight, brightness: b);
    scheme = dark
        ? scheme.copyWith(
            primary: _accentDark,
            onPrimary: const Color(0xFF04121C),
            surface: const Color(0xFF08090B),
            onSurface: const Color(0xFFF1F2F4),
            onSurfaceVariant: const Color(0xFF9AA0AA),
            surfaceContainer: const Color(0xFF111317),
            surfaceContainerHighest: const Color(0xFF1C1F25),
            outlineVariant: const Color(0xFF2A2E35),
          )
        : scheme.copyWith(
            primary: _accentLight,
            surface: const Color(0xFFFAFAFA),
            surfaceContainer: Colors.white,
            surfaceContainerHighest: const Color(0xFFEEF0F3),
          );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant),
        selectedColor: scheme.primary.withValues(alpha: 0.18),
      ),
    );
  }
}
