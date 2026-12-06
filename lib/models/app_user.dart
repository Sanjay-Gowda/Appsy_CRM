import 'constants.dart';

class AppUser {
  final String id;
  final String name;
  final UserRole role;
  final String teamId;
  final String teamName;
  final String token;

  const AppUser({
    required this.id,
    required this.name,
    required this.role,
    required this.teamId,
    required this.teamName,
    required this.token,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'role': role.name,
      'teamId': teamId,
      'teamName': teamName,
      'token': token,
    };
  }

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final roleRaw = (json['role'] as String?) ?? 'executive';
    final role = UserRole.values.firstWhere(
      (r) => r.name == roleRaw,
      orElse: () => UserRole.executive,
    );
    return AppUser(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      role: role,
      teamId: (json['teamId'] as String?) ?? '',
      teamName: (json['teamName'] as String?) ?? '',
      token: (json['token'] as String?) ?? '',
    );
  }
}

