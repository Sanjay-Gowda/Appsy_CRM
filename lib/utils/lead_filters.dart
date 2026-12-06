import '../models/lead.dart';
import '../models/lead_status.dart';
import 'date_utils.dart';

DateTime startOfToday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

bool isInactiveFinalStatus(Lead lead) {
  return lead.status == LeadStatus.closed ||
      lead.status == LeadStatus.lost ||
      lead.status == LeadStatus.booked;
}

bool isNewToday(Lead lead) {
  return isSameDay(lead.createdAt, DateTime.now()) &&
      lead.followUps.isEmpty;
}

bool isPendingNoFollowUp(Lead lead) {
  return lead.followUps.isEmpty && lead.createdAt.isBefore(startOfToday());
}

bool hasOverdueFollowUp(Lead lead) {
  if (lead.followUps.isEmpty) return false;
  final now = DateTime.now();
  final hasFutureOrToday = lead.followUps.any(
    (f) => f.date.isAfter(now) || isSameDay(f.date, now),
  );
  if (hasFutureOrToday) return false;
  return lead.followUps.any((f) => f.date.isBefore(startOfToday()));
}

DateTime? nextFollowUpDate(Lead lead) {
  if (lead.followUps.isEmpty) return null;
  final now = DateTime.now();
  final sorted = [...lead.followUps]
    ..sort((a, b) => a.date.compareTo(b.date));
  for (final f in sorted) {
    if (f.date.isAfter(now) || isSameDay(f.date, now)) return f.date;
  }
  return sorted.last.date;
}
