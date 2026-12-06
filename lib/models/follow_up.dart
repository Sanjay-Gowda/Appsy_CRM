class FollowUp {
  final String id;
  final String note;
  final DateTime date;
  final DateTime createdAt;

  FollowUp({
    required this.id,
    required this.note,
    required this.date,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'note': note,
      'date': date.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory FollowUp.fromJson(Map<String, dynamic> json) {
    final dateRaw = json['date'] as String?;
    final createdRaw = json['createdAt'] as String?;
    final parsedDate = dateRaw != null ? DateTime.tryParse(dateRaw) : null;
    final parsedCreated =
        createdRaw != null ? DateTime.tryParse(createdRaw) : null;

    return FollowUp(
      id: json['id'] as String,
      note: json['note'] as String,
      date: parsedDate ?? DateTime.now(),
      createdAt: parsedCreated ?? parsedDate ?? DateTime.now(),
    );
  }
}
