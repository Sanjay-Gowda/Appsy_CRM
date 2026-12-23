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
  late final Future<List<Lead>> _leads = LeadStore.load();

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
    return FutureBuilder<List<Lead>>(
      future: _leads,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('Could not load reports.'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(padding: const EdgeInsets.all(16), children: [
          _report('By agent', snap.data!, (l) => l.assignedTo),
          _report('By source', snap.data!, (l) => l.source),
        ]);
      },
    );
  }
}
