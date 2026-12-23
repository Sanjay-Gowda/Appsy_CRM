import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lead.dart';
import '../models/lead_status.dart';
import '../utils/date_utils.dart';
import '../models/constants.dart';
import '../utils/agent_store.dart';
import '../utils/lead_visibility.dart';
import '../models/agent.dart';

class BookedPage extends StatefulWidget {
  const BookedPage({super.key});

  @override
  State<BookedPage> createState() => _BookedPageState();
}

class _BookedPageState extends State<BookedPage> {
  static const String _leadsStorageKey = 'appsy_leads_v1';
  final List<Lead> _leads = [];
  List<Agent> _agents = [];

  @override
  void initState() {
    super.initState();
    _loadLeads();
    _loadAgents();
  }

  Future<void> _loadLeads() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_leadsStorageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final loaded = decoded
          .map((e) => Lead.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        _leads
          ..clear()
          ..addAll(loaded);
      });
    } catch (_) {
      // ignore parse errors
    }
  }

  Future<void> _loadAgents() async {
    final list = await AgentStore.loadForUser(
      role: CurrentUser.role,
      userId: CurrentUser.id,
      team: CurrentUser.team,
      teamId: CurrentUser.teamId,
    );
    if (!mounted) return;
    setState(() => _agents = list);
  }

  List<Lead> get _visibleLeads => filterLeadsForUser(
        leads: _leads,
        role: CurrentUser.role,
        userName: CurrentUser.name,
        teamAgents: _agents,
        includeUnassignedForManagers: true,
      );

  List<Lead> get _bookedLeads =>
      _visibleLeads.where((l) => l.status == LeadStatus.booked).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Widget build(BuildContext context) {
    final items = _bookedLeads;
    final isMobile = MediaQuery.of(context).size.width < 700;

    return Padding(
      padding:
          EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Booked Leads',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _loadLeads,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('No booked leads yet'))
                : isMobile
                    ? ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 12),
                        itemBuilder: (_, index) {
                          final lead = items[index];
                          return _BookedCard(lead: lead);
                        },
                      )
                    : _BookedTable(leads: items),
          ),
        ],
      ),
    );
  }
}

class _BookedTable extends StatelessWidget {
  final List<Lead> leads;

  const _BookedTable({required this.leads});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Name')),
            DataColumn(label: Text('Phone')),
            DataColumn(label: Text('Projects')),
            DataColumn(label: Text('Booked On')),
          ],
          rows: leads.map((lead) {
            return DataRow(
              cells: [
                DataCell(Text(lead.name)),
                DataCell(Text(lead.phone)),
                DataCell(Text(lead.projects.join(', '))),
                DataCell(Text(formatDateTime(lead.createdAt))),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _BookedCard extends StatelessWidget {
  final Lead lead;

  const _BookedCard({required this.lead});

  @override
  Widget build(BuildContext context) {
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
            Text(
              lead.name,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(lead.phone, style: TextStyle(color: Colors.grey.shade700)),
            if (lead.projects.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: lead.projects.map((p) {
                  return Chip(
                    label: Text(p),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: Colors.green.shade50,
                    side: BorderSide(color: Colors.green.shade100),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Booked: ${formatDateTime(lead.createdAt)}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
