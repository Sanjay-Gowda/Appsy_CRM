import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/team.dart';

class TeamStore {
  static SupabaseClient get _client => Supabase.instance.client;

  static String normalizeId(String name) {
    final n = name.trim().toLowerCase();
    final replaced = n.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return replaced.replaceAll(RegExp(r'^-+|-+$'), '');
  }

  static Future<String> _companyId() async {
    final profile = await _client
        .from('profiles')
        .select('company_id')
        .eq('id', _client.auth.currentUser!.id)
        .single();
    return profile['company_id'] as String;
  }

  static Future<List<Team>> loadAll() async {
    final rows = await _client
        .from('teams')
        .select('id, name, manager_id')
        .order('name');
    return rows
        .map((row) => Team(
              id: row['id'].toString(),
              name: row['name'] as String,
              managerId: row['manager_id'] as String?,
            ))
        .toList();
  }

  static Future<void> saveAll(List<Team> teams) async {}

  static Future<List<Team>> ensureTeamExists(String teamName) async {
    final name = teamName.trim();
    if (name.isEmpty) return loadAll();
    final all = await loadAll();
    if (all.any((team) => team.name.toLowerCase() == name.toLowerCase())) {
      return all;
    }
    await addTeam(name);
    return loadAll();
  }

  static Future<List<Team>> addTeam(String name, {String? managerId}) async {
    final clean = name.trim();
    if (clean.isEmpty) return loadAll();
    await _client.from('teams').insert({
      'company_id': await _companyId(),
      'name': clean,
      'manager_id': managerId,
    });
    return loadAll();
  }

  static Future<List<Team>> removeTeam(String id) async {
    await _client.from('teams').delete().eq('id', id);
    return loadAll();
  }
}
