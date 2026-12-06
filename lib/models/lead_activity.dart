enum LeadActivityType { created, statusChanged, followUp, call, whatsapp, note }

class LeadActivity {
  final String id;
  final LeadActivityType type;
  final String message;
  final DateTime createdAt;

  LeadActivity({
    required this.id,
    required this.type,
    required this.message,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'message': message,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory LeadActivity.fromJson(Map<String, dynamic> json) {
    final typeRaw = json['type'] as String?;
    final createdRaw = json['createdAt'] as String?;
    final parsedCreated = createdRaw != null
        ? DateTime.tryParse(createdRaw)
        : null;

    final typeValue = LeadActivityType.values.firstWhere(
      (t) => t.name == typeRaw,
      orElse: () => LeadActivityType.followUp,
    );

    return LeadActivity(
      id: json['id'] as String,
      type: typeValue,
      message: json['message'] as String,
      createdAt: parsedCreated ?? DateTime.now(),
    );
  }
}
