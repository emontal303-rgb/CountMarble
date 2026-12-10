import 'package:flutter/material.dart';
import 'desktop/desktop_shell.dart';
import 'mobile/mobile_shell.dart';

/// Routes automatically to independent Desktop (.exe) or Mobile (.apk / iPhone Web) UI.
/// Editing DesktopShell never affects MobileShell and vice versa.
class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return const DesktopShell();
        }
        return const MobileShell();
      },
    );
  }
}
