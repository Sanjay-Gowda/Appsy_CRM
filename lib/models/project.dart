enum ProjectScope { global, team }

class Project {
  final String id;
  final String name;
  final ProjectScope scope;
  final String? managerId;

  const Project({
    required this.id,
    required this.name,
    required this.scope,
    this.managerId,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'scope': scope.name,
      'managerId': managerId,
    };
  }

  factory Project.fromJson(Map<String, dynamic> json) {
    final scopeRaw = json['scope'] as String?;
    final scope = ProjectScope.values.firstWhere(
      (s) => s.name == scopeRaw,
      orElse: () => ProjectScope.team,
    );
    return Project(
      id: json['id'] as String,
      name: json['name'] as String,
      scope: scope,
      managerId: json['managerId'] as String?,
    );
  }
}
