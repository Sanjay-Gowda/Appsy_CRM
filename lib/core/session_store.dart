import 'package:flutter/foundation.dart';
import '../models/app_user.dart';
import '../models/constants.dart';

class SessionStore {
  static final ValueNotifier<AppUser?> currentUser = ValueNotifier<AppUser?>(
    null,
  );

  static Future<void> restore() async {
    currentUser.value = null;
  }

  static Future<void> save(AppUser user) async {
    currentUser.value = user;
    _syncLegacyCurrentUser(user);
  }

  static Future<void> clear() async {
    currentUser.value = null;
  }

  static void _syncLegacyCurrentUser(AppUser user) {
    CurrentUser.id = user.id;
    CurrentUser.name = user.name;
    CurrentUser.role = user.role;
    CurrentUser.team = user.teamName;
    CurrentUser.teamId = user.teamId;
  }
}

