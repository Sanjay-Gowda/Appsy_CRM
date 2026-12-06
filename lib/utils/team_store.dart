import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/team.dart';

class TeamStore {
  static const String _key = 'appsy_teams_v1';

  static String normalizeId(String name) {
    final n = name.trim().toLowerCase();
    final replaced = n.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return replaced.replaceAll(RegExp(r'^-+|-+$'), '');
  }

  static Future<List<Team>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => Team.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((t) => t.id.trim().isNotEmpty && t.name.trim().isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveAll(List<Team> teams) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(teams.map((t) => t.toJson()).toList());
    await prefs.setString(_key, encoded);
  }

  static Future<List<Team>> ensureTeamExists(String teamName) async {
    final name = teamName.trim();
    if (name.isEmpty) return loadAll();
    final all = await loadAll();
    final id = normalizeId(name);
    final exists = all.any((t) => t.id == id);
    if (!exists) {
      all.add(Team(id: id, name: name));
      await saveAll(all);
    }
    return all;
  }

  static Future<List<Team>> addTeam(String name, {String? managerId}) async {
    final all = await loadAll();
    final clean = name.trim();
    if (clean.isEmpty) return all;
    final id = normalizeId(clean);
    final index = all.indexWhere((t) => t.id == id);
    if (index == -1) {
      all.add(Team(id: id, name: clean, managerId: managerId));
    } else {
      all[index] = all[index].copyWith(name: clean, managerId: managerId);
    }
    await saveAll(all);
    return all;
  }

  static Future<List<Team>> removeTeam(String id) async {
    final all = await loadAll();
    all.removeWhere((t) => t.id == id);
    await saveAll(all);
    return all;
  }
}

