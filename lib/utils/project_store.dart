import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/project.dart';
import '../models/constants.dart';

class ProjectStore {
  static const String _key = 'appsy_projects_v2';

  static Future<List<Project>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        if (decoded.isNotEmpty && decoded.first is String) {
          // migrate old string list -> global projects
          return decoded
              .map((e) => e.toString())
              .toSet()
              .map(
                (name) => Project(
                  id: 'global_${name.toLowerCase()}',
                  name: name,
                  scope: ProjectScope.global,
                ),
              )
              .toList();
        }
        return decoded
            .whereType<Map>()
            .map((e) => Project.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveAll(List<Project> projects) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(projects.map((p) => p.toJson()).toList());
    await prefs.setString(_key, encoded);
  }

  static Future<List<Project>> loadForUser({
    required String managerId,
    required UserRole role,
  }) async {
    final all = await loadAll();
    if (role == UserRole.owner) return all;
    return all.where((p) {
      if (p.scope == ProjectScope.global) return true;
      return p.managerId == managerId;
    }).toList();
  }

  static Future<List<Project>> addProject({
    required String name,
    required ProjectScope scope,
    String? managerId,
  }) async {
    final all = await loadAll();
    final clean = name.trim();
    if (clean.isEmpty) return all;

    final key = _keyFor(clean, scope, managerId);
    final exists = all.any(
      (p) => _keyFor(p.name, p.scope, p.managerId) == key,
    );
    if (exists) return all;

    all.add(
      Project(
        id: key,
        name: clean,
        scope: scope,
        managerId: managerId,
      ),
    );
    await saveAll(all);
    return all;
  }

  static Future<List<Project>> removeProject(Project project) async {
    final all = await loadAll();
    all.removeWhere((p) => p.id == project.id);
    await saveAll(all);
    return all;
  }

  static String _keyFor(String name, ProjectScope scope, String? managerId) {
    final base = name.trim().toLowerCase();
    final scopeKey = scope == ProjectScope.global ? 'global' : 'team';
    final managerKey = managerId ?? 'none';
    return '${scopeKey}_${managerKey}_$base';
  }
}
