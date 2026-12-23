import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/session_store.dart';
import '../models/app_user.dart';
import '../models/constants.dart';

class AuthService {
  Future<AppUser> login({
    required String username,
    required String password,
  }) async {
    final response = await Supabase.instance.client.auth.signInWithPassword(
      email: username.trim(),
      password: password,
    );
    final authUser = response.user;
    if (authUser == null) throw const AuthException('Sign in failed.');
    final user = await fetchProfile(authUser.id);
    await SessionStore.save(user);
    return user;
  }

  Future<AppUser> fetchProfile(String userId) async {
    final client = Supabase.instance.client;
    final profile = await client
        .from('profiles')
        .select('id, full_name, role, team_id, active')
        .eq('id', userId)
        .single();
    if (profile['active'] != true) {
      throw const AuthException('This account has been deactivated.');
    }
    final role = UserRole.values.firstWhere(
      (role) => role.name == profile['role'],
      orElse: () => UserRole.executive,
    );
    final teamId = (profile['team_id'] as String?) ?? '';
    String teamName = '';
    if (teamId.isNotEmpty) {
      final team = await client
          .from('teams')
          .select('name')
          .eq('id', teamId)
          .maybeSingle();
      teamName = (team?['name'] as String?) ?? '';
    }
    final session = client.auth.currentSession;
    return AppUser(
      id: userId,
      name: (profile['full_name'] as String?) ?? '',
      role: role,
      teamId: teamId,
      teamName: teamName,
      token: session?.accessToken ?? '',
    );
  }

  Future<void> logout() async {
    await Supabase.instance.client.auth.signOut();
    await SessionStore.clear();
  }
}

