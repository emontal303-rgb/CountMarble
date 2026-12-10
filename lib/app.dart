import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/security/license_service.dart';
import 'features/shell/adaptive_shell.dart';
import 'features/settings/license_lock_screen.dart';

class CountMarbleApp extends ConsumerWidget {
  const CountMarbleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeSettings = ref.watch(themeProvider);
    final license = ref.watch(licenseProvider);

    return MaterialApp(
      title: 'CountMarble ERP',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: themeSettings.mode,
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(themeSettings.fontScaleFactor),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: license.isAllowed ? const AdaptiveShell() : const LicenseLockScreen(),
    );
  }
}
