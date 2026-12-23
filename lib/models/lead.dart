import 'follow_up.dart';
import 'lead_status.dart';
import 'lead_activity.dart';

class Lead {
  final String id;
  final String name;
  final String phone;
  final String source;
  final String assignedTo;
  final String assignedAgentId;
  final String teamId;
  final LeadStatus status;
  final List<FollowUp> followUps;
  final List<LeadActivity> activities;
  final List<String> projects;
  final DateTime createdAt;

  const Lead({
    required this.id,
    required this.name,
    required this.phone,
    this.source = '',
    this.assignedTo = '',
    this.assignedAgentId = '',
    this.teamId = '',
    required this.status,
    required this.followUps,
    this.activities = const [],
    this.projects = const [],
    required this.createdAt,
  });

  /// 🔥 Immutable update helper
  Lead copyWith({
    String? id,
    String? name,
    String? phone,
    String? source,
    String? assignedTo,
    String? assignedAgentId,
    String? teamId,
    LeadStatus? status,
    List<FollowUp>? followUps,
    List<LeadActivity>? activities,
    List<String>? projects,
    DateTime? createdAt,
  }) {
    return Lead(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      source: source ?? this.source,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedAgentId: assignedAgentId ?? this.assignedAgentId,
      teamId: teamId ?? this.teamId,
      status: status ?? this.status,
      followUps: followUps ?? this.followUps,
      activities: activities ?? this.activities,
      projects: projects ?? this.projects,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'source': source,
      'assignedTo': assignedTo,
      'assignedAgentId': assignedAgentId,
      'teamId': teamId,
      'status': status.name,
      'followUps': followUps.map((f) => f.toJson()).toList(),
      'activities': activities.map((a) => a.toJson()).toList(),
      'projects': projects,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Lead.fromJson(Map<String, dynamic> json) {
    final statusRaw = json['status'];
    LeadStatus statusValue;
    if (statusRaw is String) {
      statusValue = LeadStatus.values.firstWhere(
        (s) => s.name == statusRaw,
        orElse: () => LeadStatus.newLead,
      );
    } else {
      statusValue = LeadStatus.newLead;
    }

    final followUpsRaw = json['followUps'];
    final followUpsList = followUpsRaw is List
        ? followUpsRaw
              .whereType<Map<String, dynamic>>()
              .map(FollowUp.fromJson)
              .toList()
        : <FollowUp>[];

    final activitiesRaw = json['activities'];
    final activitiesList = activitiesRaw is List
        ? activitiesRaw
              .whereType<Map<String, dynamic>>()
              .map(LeadActivity.fromJson)
              .toList()
        : <LeadActivity>[];

    final createdRaw = json['createdAt'] as String?;
    final createdAt = createdRaw != null ? DateTime.tryParse(createdRaw) : null;
    final projectsRaw = json['projects'];
    final projectsList = projectsRaw is List
        ? projectsRaw
              .map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList()
        : <String>[];

    return Lead(
      id: json['id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String,
      source: (json['source'] as String?) ?? '',
      assignedTo: (json['assignedTo'] as String?) ?? '',
      assignedAgentId: (json['assignedAgentId'] as String?) ?? '',
      teamId: (json['teamId'] as String?) ?? '',
      status: statusValue,
      followUps: followUpsList,
      activities: activitiesList,
      projects: projectsList,
      createdAt: createdAt ?? DateTime.now(),
    );
  }
}
