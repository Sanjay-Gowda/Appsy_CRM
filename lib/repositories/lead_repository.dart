import '../models/lead.dart';
import '../services/api_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/app_config.dart';
import '../models/lead_status.dart';
import '../models/follow_up.dart';
import '../models/lead_activity.dart';

class LeadRepository {
  final ApiClient _api = ApiClient();

  Future<List<Lead>> fetchLeads({int offset = 0, int limit = 50}) async {
    if (AppConfig.hasSupabaseConfig) {
      final rows = await Supabase.instance.client
          .from('leads')
          .select(
            '*, assigned_agent:profiles!assigned_agent_id(full_name), lead_projects(project:projects(name)), follow_ups(*), activities(*)',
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
      final inserted = await Supabase.instance.client
          .from('leads')
          .insert(_toSupabase(lead))
          .select(
            '*, assigned_agent:profiles!assigned_agent_id(full_name), lead_projects(project:projects(name)), follow_ups(*), activities(*)',
          )
          .single();
      return _fromSupabase(inserted);
    }
    final res = await _api.postJson('/leads', lead.toJson());
    return Lead.fromJson(res);
  }

  Future<Lead> updateLead(Lead lead) async {
    if (AppConfig.hasSupabaseConfig) {
      final updated = await Supabase.instance.client
          .from('leads')
          .update(_toSupabase(lead))
          .eq('id', lead.id)
          .select(
            '*, assigned_agent:profiles!assigned_agent_id(full_name), lead_projects(project:projects(name)), follow_ups(*), activities(*)',
          )
          .single();
      return _fromSupabase(updated);
    }
    final res = await _api.patchJson('/leads/${lead.id}', lead.toJson());
    return Lead.fromJson(res);
  }

  Future<void> deleteLead(String leadId) async {
    if (AppConfig.hasSupabaseConfig) {
      await Supabase.instance.client.from('leads').delete().eq('id', leadId);
      return;
    }
    await _api.delete('/leads/$leadId');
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
        message: (map['details'] as Map?)?['message']?.toString() ??
            map['activity_type'].toString(),
        createdAt: DateTime.parse(map['created_at'].toString()),
      );
    }).toList();
    return Lead(
      id: row['id'].toString(),
      name: row['name'].toString(),
      phone: row['phone'].toString(),
      source: row['source']?.toString() ?? '',
      assignedTo: assigned is Map ? assigned['full_name']?.toString() ?? '' : '',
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
      'status': lead.status.name,
      'lost_reason': lead.status == LeadStatus.lost ? 'Not specified' : null,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }
}
