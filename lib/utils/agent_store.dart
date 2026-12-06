import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/agent.dart';
import '../models/constants.dart';
import 'team_store.dart';

class AgentStore {
  static const String _key = 'appsy_agents_v1';
  static String _norm(String value) => value.trim().toLowerCase();

  static Future<List<Agent>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => Agent.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveAll(List<Agent> agents) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(agents.map((a) => a.toJson()).toList());
    await prefs.setString(_key, encoded);
  }

  static Future<List<Agent>> addAgent(Agent agent) async {
    final all = await loadAll();
    await TeamStore.ensureTeamExists(agent.team);
    all.add(agent);
    await saveAll(all);
    return all;
  }

  static Future<List<Agent>> loadForUser({
    required UserRole role,
    required String userId,
    required String team,
    String? teamId,
  }) async {
    final all = await loadAll();
    if (role == UserRole.owner) return all;
    if (role == UserRole.manager) {
      final byId = (teamId ?? '').trim();
      if (byId.isNotEmpty) {
        final matched = all.where((a) => _norm(a.teamId) == _norm(byId)).toList();
        if (matched.isNotEmpty) return matched;
      }
      final teamKey = _norm(team);
      return all.where((a) => _norm(a.team) == teamKey).toList();
    }
    // executive: only self
    final selfId = _norm(userId);
    final selfName = _norm(CurrentUser.name);
    return all
        .where((a) => _norm(a.id) == selfId || _norm(a.name) == selfName)
        .toList();
  }
}
