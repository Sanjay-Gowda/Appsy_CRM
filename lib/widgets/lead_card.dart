import 'package:appsy_crm/models/lead_status.dart';
import 'package:material_ui/material_ui.dart';
import '../models/lead.dart';

class LeadCard extends StatelessWidget {
  final Lead lead;
  final bool overdue;
  final bool pending;
  final bool isNew;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onAddFollowUp;
  final VoidCallback? onDelete;

  const LeadCard({
    super.key,
    required this.lead,
    required this.overdue,
    required this.pending,
    required this.isNew,
    required this.onTap,
    required this.onEdit,
    required this.onAddFollowUp,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lead.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (overdue) _pill('Overdue', Colors.red),
                        if (!overdue && pending)
                          _pill('Pending', Colors.orange),
                        if (!overdue && !pending && isNew)
                          _pill('New', Colors.blueGrey),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      lead.phone,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                    if (lead.source.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Source: ${lead.source}',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (lead.assignedTo.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Assigned: ${lead.assignedTo}',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Chip(
                      label: Text(lead.status.label),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: Colors.grey.shade100,
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                    if (lead.projects.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: lead.projects.map((p) {
                          return Chip(
                            label: Text(p),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.blueGrey.shade50,
                            side: BorderSide(color: Colors.blueGrey.shade100),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'followup') onAddFollowUp();
                  if (value == 'delete' && onDelete != null) onDelete!();
                },
                itemBuilder: (_) {
                  return [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    const PopupMenuItem(
                      value: 'followup',
                      child: Text('Add Follow-up'),
                    ),
                    if (onDelete != null)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Delete',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String label, Color color) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 11),
      ),
    );
  }
}
