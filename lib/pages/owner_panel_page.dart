import 'package:material_ui/material_ui.dart';
import '../models/lead.dart';
import '../models/lead_status.dart';
import '../utils/lead_filters.dart';
import '../utils/lead_store.dart';

class OwnerPanelPage extends StatefulWidget {
  const OwnerPanelPage({super.key});

  @override
  State<OwnerPanelPage> createState() => _OwnerPanelPageState();
}

class _OwnerPanelPageState extends State<OwnerPanelPage> {
  late Future<List<Lead>> _leads;
  DateTimeRange _range = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 30)),
    end: DateTime.now(),
  );

  @override
  void initState() {
    super.initState();
    _leads = LeadStore.load();
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 365 * 5)),
      lastDate: DateTime.now(),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() {
        _range = picked;
        _leads = LeadStore.load();
      });
    }
  }

  Widget _report(String title, List<Lead> leads, String Function(Lead) by) {
    final groups = <String, List<Lead>>{};
    for (final l in leads) {
      final k = by(l).isEmpty ? 'Not set' : by(l);
      groups.putIfAbsent(k, () => []).add(l);
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          for (final g in groups.entries)
            ListTile(
              title: Text(g.key),
              subtitle: Text(
                  '${g.value.length} leads, '
                  '${g.value.where((l) => l.status == LeadStatus.booked).length} booked, '
                  '${g.value.where((l) => !isInactiveFinalStatus(l) && hasOverdueFollowUp(l)).length} overdue'),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${_range.start.toLocal().toIso8601String().substring(0, 10)} '
                  'to ${_range.end.toLocal().toIso8601String().substring(0, 10)}',
                ),
              ),
              OutlinedButton(
                onPressed: _pickRange,
                child: const Text('Change date range'),
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Lead>>(
            future: _leads,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Could not load reports.'),
                      OutlinedButton(
                        onPressed: () => setState(() => _leads = LeadStore.load()),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              }
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final start = DateTime(
                _range.start.year,
                _range.start.month,
                _range.start.day,
              );
              final end = DateTime(
                _range.end.year,
                _range.end.month,
                _range.end.day,
                23,
                59,
                59,
              );
              final inRange = snap.data!
                  .where((lead) =>
                      !lead.createdAt.isBefore(start) &&
                      !lead.createdAt.isAfter(end))
                  .toList();
              if (inRange.isEmpty) {
                return const Center(child: Text('No reports for this date range'));
              }
              return ListView(padding: const EdgeInsets.all(16), children: [
                _report('Funnel', inRange, (l) => l.status.label),
                _report('By agent', inRange, (l) => l.assignedTo),
                _report('By source', inRange, (l) => l.source),
              ]);
            },
          ),
        ),
      ],
    );
  }
}
