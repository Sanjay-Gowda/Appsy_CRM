import '../models/lead.dart';
import '../services/api_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/app_config.dart';
import '../models/lead_status.dart';
import '../models/follow_up.dart';
import '../models/lead_activity.dart';

class LeadRepository {
  final ApiClient _api = ApiClient();
  SupabaseClient get _client => Supabase.instance.client;

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  Future<List<Lead>> fetchLeads({int offset = 0, int limit = 50}) async {
    if (AppConfig.hasSupabaseConfig) {
      final rows = await _client
          .from('leads')
          .select(
            '*, assigned_agent:profiles!assigned_agent_id(id,full_name), lead_projects(project:projects(id,name)), follow_ups(*), activities(*)',
          )
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);
      return rows.map(_fromSupabase).toList();
    }
    final list = await _api.getList('/leads');
    return list
        .map((e) => Lead.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Lead> createLead(Lead lead) async {
    if (AppConfig.hasSupabaseConfig) {
      final inserted = await _client
          .from('leads')
          .insert(_toSupabase(lead))
          .select('id')
          .single();
      final id = inserted['id'].toString();
      await _syncRelated(id, lead);
      return fetchLead(id);
    }
    final res = await _api.postJson('/leads', lead.toJson());
    return Lead.fromJson(res);
  }

  Future<Lead> updateLead(Lead lead) async {
    if (AppConfig.hasSupabaseConfig) {
      await _client.from('leads').update(_toSupabase(lead)).eq('id', lead.id);
      await _syncRelated(lead.id, lead);
      return fetchLead(lead.id);
    }
    final res = await _api.patchJson('/leads/${lead.id}', lead.toJson());
    return Lead.fromJson(res);
  }

  Future<Lead> fetchLead(String id) async {
    final row = await _client
        .from('leads')
        .select(
          '*, assigned_agent:profiles!assigned_agent_id(id,full_name), lead_projects(project:projects(id,name)), follow_ups(*), activities(*)',
        )
        .eq('id', id)
        .single();
    return _fromSupabase(row);
  }

  Future<void> deleteLead(String leadId) async {
    if (AppConfig.hasSupabaseConfig) {
      await _client.from('leads').delete().eq('id', leadId);
      return;
    }
    await _api.delete('/leads/$leadId');
  }

  Future<void> _syncRelated(String leadId, Lead lead) async {
    await _syncProjects(leadId, lead.projects);
    await _syncFollowUps(leadId, lead);
    await _syncActivities(leadId, lead);
  }

  Future<void> _syncProjects(String leadId, List<String> projectNames) async {
    await _client.from('lead_projects').delete().eq('lead_id', leadId);
    if (projectNames.isEmpty) return;
    final projects = await _client.from('projects').select('id,name');
    final ids = projects
        .where((row) => projectNames.contains(row['name']?.toString()))
        .map((row) => row['id'].toString())
        .toSet();
    if (ids.isEmpty) return;
    await _client
        .from('lead_projects')
        .insert(
          ids
              .map((projectId) => {'lead_id': leadId, 'project_id': projectId})
              .toList(),
        );
  }

  Future<void> _syncFollowUps(String leadId, Lead lead) async {
    final profile = await _client
        .from('profiles')
        .select('company_id')
        .eq('id', _client.auth.currentUser!.id)
        .single();
    for (final followUp in lead.followUps) {
      final payload = {
        'company_id': profile['company_id'],
        'lead_id': leadId,
        'assigned_agent_id': lead.assignedAgentId.isEmpty
            ? null
            : lead.assignedAgentId,
        'due_at': followUp.date.toUtc().toIso8601String(),
        'kind': 'follow_up',
        'notes': followUp.note,
      };
      if (_uuid.hasMatch(followUp.id)) {
        await _client.from('follow_ups').upsert({
          ...payload,
          'id': followUp.id,
        });
      } else {
        await _client.from('follow_ups').insert(payload);
      }
    }
  }

  Future<void> _syncActivities(String leadId, Lead lead) async {
    final profile = await _client
        .from('profiles')
        .select('company_id')
        .eq('id', _client.auth.currentUser!.id)
        .single();
    final existing = await _client
        .from('activities')
        .select('id')
        .eq('lead_id', leadId);
    final existingIds = existing.map((row) => row['id'].toString()).toSet();
    for (final activity in lead.activities) {
      if (_uuid.hasMatch(activity.id) && existingIds.contains(activity.id)) {
        continue;
      }
      await _client.from('activities').insert({
        'company_id': profile['company_id'],
        'lead_id': leadId,
        'actor_id': _client.auth.currentUser!.id,
        'activity_type': activity.type.name,
        'details': {'message': activity.message},
      });
    }
  }

  Lead _fromSupabase(Map<String, dynamic> row) {
    final assigned = row['assigned_agent'];
    final projects = (row['lead_projects'] as List? ?? const [])
        .map((entry) {
          final project = entry is Map ? entry['project'] : null;
          if (project is Map) return project['name']?.toString() ?? '';
          return '';
        })
        .where((name) => name.isNotEmpty)
        .toList();
    final statusRaw = row['status']?.toString() ?? 'newLead';
    final status = LeadStatus.values.firstWhere(
      (status) =>
          status.name == statusRaw ||
          status.name.replaceAll('Lead', '').toLowerCase() ==
              statusRaw.toLowerCase(),
      orElse: () => LeadStatus.newLead,
    );
    final followUps = (row['follow_ups'] as List? ?? const []).map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      return FollowUp(
        id: map['id'].toString(),
        note: map['notes']?.toString() ?? '',
        date: DateTime.parse(map['due_at'].toString()),
        createdAt: DateTime.parse(map['created_at'].toString()),
      );
    }).toList();
    final activities = (row['activities'] as List? ?? const []).map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      final type = LeadActivityType.values.firstWhere(
        (type) => type.name == map['activity_type'],
        orElse: () => LeadActivityType.note,
      );
      return LeadActivity(
        id: map['id'].toString(),
        type: type,
        message:
            (map['details'] as Map?)?['message']?.toString() ??
            map['activity_type'].toString(),
        createdAt: DateTime.parse(map['created_at'].toString()),
      );
    }).toList();
    return Lead(
      id: row['id'].toString(),
      name: row['name'].toString(),
      phone: row['phone'].toString(),
      source: row['source']?.toString() ?? '',
      assignedTo: assigned is Map
          ? assigned['full_name']?.toString() ?? ''
          : '',
      assignedAgentId: row['assigned_agent_id']?.toString() ?? '',
      teamId: row['team_id']?.toString() ?? '',
      status: status,
      followUps: followUps,
      activities: activities,
      projects: projects,
      createdAt: DateTime.parse(row['created_at'].toString()),
    );
  }

  Map<String, dynamic> _toSupabase(Lead lead) {
    return {
      'name': lead.name,
      'phone': lead.phone,
      'source': lead.source,
      'assigned_agent_id': lead.assignedAgentId.isEmpty
          ? null
          : lead.assignedAgentId,
      'team_id': lead.teamId.isEmpty ? null : lead.teamId,
      'status': lead.status.name,
      'lost_reason': lead.status == LeadStatus.lost ? 'Not specified' : null,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }
}
