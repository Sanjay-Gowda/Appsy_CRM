class Agent {
  final String id;
  final String name;
  final String role; // owner / manager / executive
  final String teamId;
  final String team;

  const Agent({
    required this.id,
    required this.name,
    required this.role,
    required this.teamId,
    required this.team,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'role': role,
      'teamId': teamId,
      'team': team,
    };
  }

  static String _teamIdFromName(String teamName) {
    final n = teamName.trim().toLowerCase();
    final replaced = n.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return replaced.replaceAll(RegExp(r'^-+|-+$'), '');
  }

  factory Agent.fromJson(Map<String, dynamic> json) {
    final teamName = (json['team'] as String?) ?? 'Team A';
    return Agent(
      id: json['id'] as String,
      name: json['name'] as String,
      role: (json['role'] as String?) ?? 'executive',
      teamId: (json['teamId'] as String?) ?? _teamIdFromName(teamName),
      team: teamName,
    );
  }
}
