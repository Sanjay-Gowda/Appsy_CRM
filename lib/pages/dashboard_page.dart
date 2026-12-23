import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lead.dart';
import '../models/lead_status.dart';
import '../utils/lead_filters.dart';
import '../widgets/site_visit_calendar.dart';
import '../models/constants.dart';
import '../utils/agent_store.dart';
import '../utils/lead_visibility.dart';
import '../models/agent.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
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

  List<Lead> get _siteVisitLeads =>
      _visibleLeads.where((l) => l.status == LeadStatus.siteVisit).toList();

  int get _totalLeads => _visibleLeads.length;
  int get _overdue => _visibleLeads.where(hasOverdueFollowUp).length;
  int get _pending => _visibleLeads
      .where((l) => isPendingNoFollowUp(l) && !isInactiveFinalStatus(l))
      .length;
  int get _booked =>
      _visibleLeads.where((l) => l.status == LeadStatus.booked).length;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 700;
        final columns = constraints.maxWidth >= 1100
            ? 4
            : (constraints.maxWidth >= 760 ? 2 : 1);
        final spacing = 12.0;
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return SingleChildScrollView(
          padding:
              EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Dashboard',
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
              const SizedBox(height: 10),
              Text(
                'Quick Metrics',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  _StatCard(
                    width: cardWidth,
                    label: 'Total Leads',
                    value: _totalLeads,
                    icon: Icons.all_inbox,
                  ),
                  _StatCard(
                    width: cardWidth,
                    label: 'Overdue',
                    value: _overdue,
                    icon: Icons.warning_amber,
                    accent: Colors.red,
                  ),
                  _StatCard(
                    width: cardWidth,
                    label: 'Pending',
                    value: _pending,
                    icon: Icons.schedule,
                    accent: Colors.orange,
                  ),
                  _StatCard(
                    width: cardWidth,
                    label: 'Booked',
                    value: _booked,
                    icon: Icons.verified,
                    accent: Colors.green,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (isMobile)
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: ExpansionTile(
                    title: const Text(
                      'Site Visit Calendar',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    childrenPadding: const EdgeInsets.all(12),
                    children: [
                      SiteVisitCalendar(
                        leads: _siteVisitLeads,
                        nextFollowUpDate: nextFollowUpDate,
                      ),
                    ],
                  ),
                )
              else
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: SiteVisitCalendar(
                      leads: _siteVisitLeads,
                      nextFollowUpDate: nextFollowUpDate,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int value;
  final double width;
  final IconData icon;
  final Color? accent;

  const _StatCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final color = accent ?? Colors.blueGrey;
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        color: Colors.white,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Text(
                  value.toString(),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
