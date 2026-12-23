import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/project.dart';
import '../models/constants.dart';

class ProjectStore {
  static SupabaseClient get _client => Supabase.instance.client;

  static Future<String> _companyId() async {
    final profile = await _client
        .from('profiles')
        .select('company_id')
        .eq('id', _client.auth.currentUser!.id)
        .single();
    return profile['company_id'] as String;
  }

  static Future<List<Project>> loadAll() async {
    final rows = await _client
        .from('projects')
        .select('id, name')
        .eq('active', true)
        .order('name');
    return rows
        .map((row) => Project(
              id: row['id'].toString(),
              name: row['name'] as String,
              scope: ProjectScope.global,
            ))
        .toList();
  }

  static Future<void> saveAll(List<Project> projects) async {}

  static Future<List<Project>> loadForUser({
    required String managerId,
    required UserRole role,
  }) async =>
      loadAll();

  static Future<List<Project>> addProject({
    required String name,
    required ProjectScope scope,
    String? managerId,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty) return loadAll();
    await _client.from('projects').insert({
      'company_id': await _companyId(),
      'name': clean,
      'active': true,
    });
    return loadAll();
  }

  static Future<List<Project>> removeProject(Project project) async {
    await _client.from('projects').delete().eq('id', project.id);
    return loadAll();
  }
}
