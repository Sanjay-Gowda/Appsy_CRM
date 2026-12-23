import 'package:material_ui/material_ui.dart';
import '../models/lead.dart';
import '../utils/date_utils.dart';

class SiteVisitPanel extends StatelessWidget {
  final List<Lead> leads;
  final DateTime? Function(Lead lead) nextFollowUpDate;

  const SiteVisitPanel({
    super.key,
    required this.leads,
    required this.nextFollowUpDate,
  });

  @override
  Widget build(BuildContext context) {
    if (leads.isEmpty) return const SizedBox.shrink();

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Site Visit Schedule',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: leads.length,
              separatorBuilder: (_, _) => const Divider(height: 16),
              itemBuilder: (_, index) {
                final lead = leads[index];
                final dt = nextFollowUpDate(lead);
                final when = dt != null ? formatDateTime(dt) : 'No date set';
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.event, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lead.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            when,
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                          if (lead.projects.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: lead.projects.map((p) {
                                return Chip(
                                  label: Text(p),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: Colors.blueGrey.shade50,
                                  side: BorderSide(
                                    color: Colors.blueGrey.shade100,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
