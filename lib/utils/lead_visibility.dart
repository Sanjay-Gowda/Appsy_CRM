import '../models/lead.dart';
import '../models/agent.dart';
import '../models/constants.dart';

String _norm(String value) => value.trim().toLowerCase();

List<Lead> filterLeadsForUser({
  required List<Lead> leads,
  required UserRole role,
  required String userName,
  required List<Agent> teamAgents,
  bool includeUnassignedForManagers = true,
}) {
  if (role == UserRole.owner) return leads;

  if (role == UserRole.manager) {
    final teamNames =
        teamAgents.map((a) => _norm(a.name)).where((n) => n.isNotEmpty).toSet();
    return leads.where((lead) {
      final assigned = _norm(lead.assignedTo);
      if (assigned.isEmpty) return includeUnassignedForManagers;
      return teamNames.contains(assigned);
    }).toList();
  }

  // executive
  final self = _norm(userName);
  return leads.where((lead) => _norm(lead.assignedTo) == self).toList();
}

