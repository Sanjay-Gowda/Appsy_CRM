import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../app_shell.dart';
import '../core/session_store.dart';
import '../models/constants.dart';
import '../services/auth_service.dart';
import 'login_page.dart';
import 'set_password_page.dart';
import 'dart:async';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<AuthState> _authEvents;
  bool _loadingProfile = false;
  String? _profileError;
  bool _settingPassword = false;
  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();
    _authEvents = Supabase.instance.client.auth.onAuthStateChange;
    _authSubscription = _authEvents.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery && mounted) {
        setState(() => _settingPassword = true);
      }
    });
    _loadCurrentSession();
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  Future<void> _loadCurrentSession() async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) {
      SessionStore.currentUser.value = null;
      return;
    }
    await _loadProfile(session.user.id);
  }

  Future<void> _loadProfile(String userId) async {
    if (_loadingProfile) return;
    setState(() {
      _loadingProfile = true;
      _profileError = null;
    });
    try {
      final user = await AuthService().fetchProfile(userId);
      CurrentUser.id = user.id;
      CurrentUser.name = user.name;
      CurrentUser.role = user.role;
      CurrentUser.team = user.teamName;
      CurrentUser.teamId = user.teamId;
      SessionStore.currentUser.value = user;
    } catch (error) {
      if (mounted) setState(() => _profileError = error.toString());
    } finally {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: _authEvents,
      builder: (context, snapshot) {
        final session =
            snapshot.data?.session ??
            Supabase.instance.client.auth.currentSession;
        if (_settingPassword ||
            snapshot.data?.event == AuthChangeEvent.passwordRecovery) {
          return SetPasswordPage(
            onComplete: () {
              if (mounted) setState(() => _settingPassword = false);
            },
          );
        }
        if (session == null) return const LoginPage();
        if (_loadingProfile) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (_profileError != null) {
          return Scaffold(body: Center(child: Text(_profileError!)));
        }
        final user = SessionStore.currentUser.value;
        if (user == null) {
          _loadProfile(session.user.id);
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return const AppShell();
      },
    );
  }
}
