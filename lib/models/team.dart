class Team {
  final String id;
  final String name;
  final String? managerId;
  final bool isActive;

  const Team({
    required this.id,
    required this.name,
    this.managerId,
    this.isActive = true,
  });

  Team copyWith({
    String? id,
    String? name,
    String? managerId,
    bool? isActive,
  }) {
    return Team(
      id: id ?? this.id,
      name: name ?? this.name,
      managerId: managerId ?? this.managerId,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'managerId': managerId,
      'isActive': isActive,
    };
  }

  factory Team.fromJson(Map<String, dynamic> json) {
    return Team(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      managerId: json['managerId'] as String?,
      isActive: (json['isActive'] as bool?) ?? true,
    );
  }
}

