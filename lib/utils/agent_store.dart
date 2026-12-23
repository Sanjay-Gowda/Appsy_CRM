import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/agent.dart';
import '../models/constants.dart';

class AgentStore {
  static SupabaseClient get _client => Supabase.instance.client;
  static String _norm(String value) => value.trim().toLowerCase();

  static Future<List<Agent>> loadAll() async {
    final rows = await _client
        .from('profiles')
        .select('id, full_name, role, team_id, active, teams(name)')
        .eq('active', true)
        .order('full_name');
    return rows.map((row) {
      final team = row['teams'];
      final teamName = team is Map ? (team['name']?.toString() ?? '') : '';
      final teamId = row['team_id']?.toString() ?? '';
      return Agent(
        id: row['id'].toString(),
        name: row['full_name'] as String,
        role: row['role'] as String,
        teamId: teamId,
        team: teamName,
      );
    }).toList();
  }

  static Future<void> saveAll(List<Agent> agents) async {}

  static Future<void> inviteAgent({
    required String email,
    required String name,
    required String role,
    required String teamId,
  }) async {
    final response = await _client.functions.invoke(
      'manage-users',
      body: {
        'action': 'invite',
        'email': email.trim(),
        'full_name': name.trim(),
        'role': role,
        'team_id': teamId,
      },
    );
    if (response.status >= 400) {
      final data = response.data;
      final message = data is Map
          ? data['error']?.toString()
          : data?.toString();
      throw Exception(
        message?.isNotEmpty == true
            ? message
            : 'Invitation failed (${response.status}).',
      );
    }
    if (response.data is Map && (response.data as Map)['error'] != null) {
      throw Exception((response.data as Map)['error'].toString());
    }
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
        final matched = all
            .where((a) => _norm(a.teamId) == _norm(byId))
            .toList();
        if (matched.isNotEmpty) return matched;
      }
      final teamKey = _norm(team);
      return all.where((a) => _norm(a.team) == teamKey).toList();
    }
    final selfId = _norm(userId);
    final selfName = _norm(CurrentUser.name);
    return all
        .where((a) => _norm(a.id) == selfId || _norm(a.name) == selfName)
        .toList();
  }
}
