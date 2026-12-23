// lib/app_shell.dart
import 'package:material_ui/material_ui.dart';
import 'desktop_shell.dart';
import 'mobile_shell.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const int desktopBreakpoint = 1024; // changeable single source

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;

          // Debug: remove after development
          // debugPrint('Layout width: $width');

          if (width >= desktopBreakpoint) {
            return const DesktopShell();
          } else {
            return const MobileShell();
          }
        },
      ),
    );
  }
}
