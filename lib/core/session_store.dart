import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_user.dart';
import '../models/constants.dart';

class SessionStore {
  static const String _key = 'appsy_session_v1';
  static final ValueNotifier<AppUser?> currentUser = ValueNotifier<AppUser?>(
    null,
  );

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      currentUser.value = null;
      return;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final user = AppUser.fromJson(map);
      currentUser.value = user;
      _syncLegacyCurrentUser(user);
    } catch (_) {
      currentUser.value = null;
    }
  }

  static Future<void> save(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(user.toJson()));
    currentUser.value = user;
    _syncLegacyCurrentUser(user);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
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

