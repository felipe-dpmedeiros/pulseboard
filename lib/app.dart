import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/settings_provider.dart';
import 'screens/app_lock_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell_screen.dart';
import 'theme/app_theme.dart';

class PulseBoardApp extends StatelessWidget {
  const PulseBoardApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;

    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        final seededLight = AppTheme.schemeFromSeed(
          seedColor: settings.seedColor,
          brightness: Brightness.light,
        );
        final seededDark = AppTheme.schemeFromSeed(
          seedColor: settings.seedColor,
          brightness: Brightness.dark,
        );

        final useDynamic = settings.useDynamicColor;
        final lightScheme =
            useDynamic ? (lightDynamic ?? seededLight) : seededLight;
        final darkScheme =
            useDynamic ? (darkDynamic ?? seededDark) : seededDark;

        final lightTheme = AppTheme.themeFromScheme(lightScheme);
        final darkTheme = AppTheme.themeFromScheme(darkScheme);

        return MaterialApp(
          title: 'PulseBoard Pro',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: settings.themeMode,
          locale: const Locale('pt', 'BR'),
          themeAnimationDuration: const Duration(milliseconds: 350),
          themeAnimationCurve: Curves.easeInOutCubic,
          home: const _AppEntryGate(),
        );
      },
    );
  }
}

class _AppEntryGate extends StatefulWidget {
  const _AppEntryGate();

  @override
  State<_AppEntryGate> createState() => _AppEntryGateState();
}

class _AppEntryGateState extends State<_AppEntryGate> {
  bool _sessionUnlocked = false;

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final settings = settingsProvider.settings;

    if (!settings.onboardingCompleted) {
      return OnboardingScreen(
        onFinish: settingsProvider.completeOnboarding,
      );
    }

    final lockEnabled =
        settings.appLockEnabled && settings.appPinHash.isNotEmpty;
    if (lockEnabled && !_sessionUnlocked) {
      return AppLockScreen(
        onUnlock: (pin) async {
          final valid = settingsProvider.verifyAppPin(pin);
          if (valid && mounted) {
            setState(() => _sessionUnlocked = true);
          }
          return valid;
        },
      );
    }

    return const ShellScreen();
  }
}
