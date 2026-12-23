import 'package:flutter/foundation.dart';
import '../core/app_config.dart';
import '../core/session_store.dart';
import '../models/app_user.dart';
import '../models/constants.dart';
import 'api_client.dart';

class AuthService {
  final ApiClient _api = ApiClient();

  Future<AppUser> login({
    required String username,
    required String password,
  }) async {
    // Remote mode
    if (AppConfig.baseUrl.trim().isNotEmpty) {
      final res = await _api.postJson('/auth/login', {
        'username': username,
        'password': password,
      });
      final user = AppUser.fromJson(res['user'] as Map<String, dynamic>)
          .copyWithToken((res['token'] as String?) ?? '');
      await SessionStore.save(user);
      return user;
    }

    // Local fallback mode for development until backend is ready.
    final u = username.trim().toLowerCase();
    // Demo accounts work in debug builds only.
    if (!kDebugMode ||
        password != '123456' ||
        !const ['owner', 'manager', 'executive'].contains(u)) {
      throw Exception('Wrong username or password.');
    }
    final AppUser user;
    if (u == 'owner') {
      user = const AppUser(
        id: 'owner-1',
        name: 'Owner',
        role: UserRole.owner,
        teamId: 'team-a',
        teamName: 'Team A',
        token: 'local-owner-token',
      );
    } else if (u == 'manager') {
      user = const AppUser(
        id: 'manager-1',
        name: 'Manager 1',
        role: UserRole.manager,
        teamId: 'team-a',
        teamName: 'Team A',
        token: 'local-manager-token',
      );
    } else {
      user = const AppUser(
        id: 'exec-1',
        name: 'Executive 1',
        role: UserRole.executive,
        teamId: 'team-a',
        teamName: 'Team A',
        token: 'local-exec-token',
      );
    }
    await SessionStore.save(user);
    return user;
  }

  Future<void> logout() async {
    await SessionStore.clear();
  }
}

extension on AppUser {
  AppUser copyWithToken(String token) {
    return AppUser(
      id: id,
      name: name,
      role: role,
      teamId: teamId,
      teamName: teamName,
      token: token,
    );
  }
}

