import 'package:material_ui/material_ui.dart';
import '../app_shell.dart';
import '../core/session_store.dart';
import '../models/app_user.dart';
import 'login_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppUser?>(
      valueListenable: SessionStore.currentUser,
      builder: (context, user, _) {
        if (user == null) return const LoginPage();
        return const AppShell();
      },
    );
  }
}

