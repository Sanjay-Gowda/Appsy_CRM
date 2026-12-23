import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
import '../core/permissions.dart';
import '../models/lead.dart';
import '../models/lead_status.dart';
import '../models/follow_up.dart';
import '../models/lead_activity.dart';
import '../models/constants.dart';
import '../utils/lead_filters.dart';
import '../utils/date_utils.dart';
import '../utils/project_store.dart';
import '../utils/agent_store.dart';
import '../utils/lead_visibility.dart';
import '../dialogs/add_lead_dialog.dart';
import '../dialogs/add_followup_dialog.dart';
import 'lead_detail_page.dart';
import '../models/project.dart';
import '../widgets/leads_action_bar.dart';
import '../widgets/lead_card.dart';
import '../models/agent.dart';
import '../repositories/lead_repository.dart';
import '../utils/lead_store.dart';

class LeadsPage extends StatefulWidget {
  final UserRole role;

  const LeadsPage({super.key, this.role = UserRole.manager});

  @override
  State<LeadsPage> createState() => _LeadsPageState();
}

class _LeadsPageState extends State<LeadsPage> {
  static const String _prefsViewFilterKey = 'appsy_view_filter';
  static const String _prefsSortKey = 'appsy_sort_order';

  final List<Lead> leads = [];
  List<Agent> _agents = [];
  final LeadRepository _leadRepository = LeadRepository();
  bool _loadingLeads = true;
  String? _leadsError;

  // --- UI State ---
  LeadStatus? selectedStatus;
  LeadViewFilter viewFilter = LeadViewFilter.all;
  LeadSortOrder sortOrder = LeadSortOrder.overdueNewest;
  String? selectedProject;
  List<Project> availableProjects = [];
  String? selectedSource;
  String? selectedAssigned;

  final TextEditingController searchController = TextEditingController();
  String searchQuery = '';

  bool get canDelete =>
      Permissions.canDeleteLeads(widget.role);

  bool get _remoteMode =>
      AppConfig.hasSupabaseConfig || AppConfig.baseUrl.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadLeads();
    _loadUiPrefs();
    _loadProjects();
    _loadAgents();
  }

  Future<void> _loadProjects() async {
    final list = await ProjectStore.loadForUser(
      managerId: CurrentUser.id,
      role: CurrentUser.role,
    );
    if (!mounted) return;
    setState(() => availableProjects = list);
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

  List<String> get _allProjects => availableProjects
      .map((p) => p.name.trim())
      .where((p) => p.isNotEmpty)
      .toSet()
      .toList()
    ..sort();

  List<Lead> get _visibleLeads {
    return filterLeadsForUser(
      leads: leads,
      role: CurrentUser.role,
      userName: CurrentUser.name,
      teamAgents: _agents,
      includeUnassignedForManagers: true,
    );
  }

  List<Lead> get filteredLeads {
    final query = searchQuery.toLowerCase();

    final filtered = _visibleLeads.where((lead) {
      if (selectedStatus != null && lead.status != selectedStatus) return false;

      switch (viewFilter) {
        case LeadViewFilter.todayNew:
          if (isInactiveFinalStatus(lead)) return false;
          if (!isNewToday(lead)) return false;
          break;
        case LeadViewFilter.pendingFollowUp:
          if (isInactiveFinalStatus(lead)) return false;
          final now = DateTime.now();
          final hasScheduled = lead.followUps.any(
            (f) => f.date.isAfter(now) || isSameDay(f.date, now),
          );
          if (!hasScheduled && !isPendingNoFollowUp(lead)) return false;
          break;
        case LeadViewFilter.overdueFollowUp:
          if (isInactiveFinalStatus(lead)) return false;
          if (!hasOverdueFollowUp(lead)) return false;
          break;
        case LeadViewFilter.siteVisit:
          if (lead.status != LeadStatus.siteVisit) return false;
          break;
        case LeadViewFilter.booked:
          if (lead.status != LeadStatus.booked) return false;
          break;
        case LeadViewFilter.all:
          break;
      }

      if (query.isNotEmpty &&
          !lead.name.toLowerCase().contains(query) &&
          !lead.phone.contains(query)) {
        return false;
      }

      if (selectedProject != null && selectedProject!.isNotEmpty) {
        final hit = lead.projects.contains(selectedProject);
        if (!hit) return false;
      }

      if (selectedSource != null && selectedSource!.isNotEmpty) {
        if (lead.source != selectedSource) return false;
      }

      if (selectedAssigned != null && selectedAssigned!.isNotEmpty) {
        if (lead.assignedTo != selectedAssigned) return false;
      }

      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (sortOrder) {
        case LeadSortOrder.overdueNewest:
          final aOverdue = hasOverdueFollowUp(a);
          final bOverdue = hasOverdueFollowUp(b);
          if (aOverdue != bOverdue) {
            return aOverdue ? -1 : 1;
          }
          return b.createdAt.compareTo(a.createdAt);
        case LeadSortOrder.newest:
          return b.createdAt.compareTo(a.createdAt);
        case LeadSortOrder.oldest:
          return a.createdAt.compareTo(b.createdAt);
      }
    });

    return filtered;
  }

  Future<void> _addLead() async {
    final lead = await showDialog<Lead>(
      context: context,
      builder: (_) => const AddLeadDialog(),
    );

    if (lead != null) {
      if (leads.any((l) => l.phone == lead.phone)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('A lead with this phone number already exists.')));
        return;
      }
      if (_remoteMode) {
        final created = await _leadRepository.createLead(lead);
        setState(() => leads.add(created));
      } else {
        setState(() => leads.add(lead));
        _saveLeads();
      }
    }
  }

  Future<void> _importLeadsFromCsv() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final bytes = result.files.single.bytes;
    if (bytes == null || bytes.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to read selected CSV file.')),
      );
      return;
    }

    final csvText = utf8.decode(bytes, allowMalformed: true);
    final lines = csvText
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (lines.isEmpty) return;

    final headers = _splitCsvLine(lines.first)
        .map((e) => e.trim().toLowerCase())
        .toList();
    final hName = headers.indexWhere((h) => h == 'name');
    final hPhone = headers.indexWhere((h) => h == 'phone');
    if (hName == -1 || hPhone == -1) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('CSV must include name and phone columns.')),
      );
      return;
    }

    final hSource = headers.indexWhere((h) => h == 'source');
    final hAssigned = headers.indexWhere(
      (h) => h == 'assigned' || h == 'assignedto' || h == 'assigned_to',
    );
    final hStatus = headers.indexWhere((h) => h == 'status');
    final hProjects = headers.indexWhere((h) => h == 'projects');

    int added = 0;
    final firstNew = leads.length;
    int skipped = 0;
    final failures = <String>[];
    final existing = <String>{
      ...leads.map((l) => l.phone),
    };
    final validAssignees = _agents
        .where((a) => a.role == 'executive')
        .map((a) => a.name.trim().toLowerCase())
        .where((a) => a.isNotEmpty)
        .toSet();

    for (var i = 1; i < lines.length; i++) {
      final cols = _splitCsvLine(lines[i]);
      if (cols.length < 2) {
        skipped++;
        failures.add('Row ${i + 1}: invalid format');
        continue;
      }
      final name = _cell(cols, hName);
      final phone = _normalizePhone(_cell(cols, hPhone));
      if (name.isEmpty || phone.length != 10) {
        skipped++;
        failures.add('Row ${i + 1}: missing name or invalid phone');
        continue;
      }
      final dedupeKey = phone;
      if (existing.contains(dedupeKey)) {
        skipped++;
        failures.add('Row ${i + 1}: duplicate lead');
        continue;
      }

      final source = _cell(cols, hSource, fallback: 'Website');
      final assignedTo = _cell(cols, hAssigned);
      final normalizedAssigned = assignedTo.trim().toLowerCase();
      if (assignedTo.isNotEmpty && !validAssignees.contains(normalizedAssigned)) {
        skipped++;
        failures.add('Row ${i + 1}: assigned executive not in your visible team');
        continue;
      }
      final status = _parseStatus(_cell(cols, hStatus));
      final projects = _cell(cols, hProjects)
          .split('|')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final now = DateTime.now();
      leads.add(
        Lead(
          id: '${now.microsecondsSinceEpoch}-$i',
          name: name,
          phone: phone,
          source: source.isEmpty ? 'Website' : source,
          assignedTo: assignedTo,
          status: status,
          followUps: const [],
          activities: [
            LeadActivity(
              id: '${now.microsecondsSinceEpoch}-$i-created',
              type: LeadActivityType.created,
              message: 'Lead imported from CSV',
              createdAt: now,
            ),
          ],
          projects: projects,
          createdAt: now,
        ),
      );
      existing.add(dedupeKey);
      added++;
    }

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {});
    if (_remoteMode) {
      for (var i = firstNew; i < leads.length; i++) {
        try {
          leads[i] = await _leadRepository.createLead(leads[i]);
        } catch (_) {
          failures.add('${leads[i].name}: not saved to server');
        }
      }
    } else {
      await _saveLeads();
    }
    messenger.showSnackBar(
      SnackBar(content: Text('CSV import done. Added: $added, Skipped: $skipped')),
    );
    if (failures.isNotEmpty && mounted) {
      await _showImportReport(failures);
    }
  }

  Future<void> _showImportReport(List<String> failures) async {
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Import Report'),
        content: SizedBox(
          width: 540,
          height: 360,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Skipped rows: ${failures.length}'),
              const SizedBox(height: 12),
              Expanded(
                child: Scrollbar(
                  thumbVisibility: true,
                  child: ListView.builder(
                    itemCount: failures.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('- ${failures[i]}'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadCsvTemplate() async {
    const template = 'name,phone,source,assigned,status,projects\n'
        'Rahul,9876543210,99acres,Arjun,follow up,GreenVille|SkyHeights\n'
        'Meena,+91 9123456789,Facebook,,new,\n';
    final messenger = ScaffoldMessenger.of(context);

    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('CSV Template'),
        content: const SizedBox(
          width: 560,
          child: SelectableText(template),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(const ClipboardData(text: template));
              if (mounted) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('Template copied')),
                );
              }
            },
            child: const Text('Copy'),
          ),
          TextButton(
            onPressed: () async {
              final xFile = XFile.fromData(
                Uint8List.fromList(utf8.encode(template)),
                mimeType: 'text/csv',
                name: 'appsy_leads_template.csv',
              );
              await SharePlus.instance.share(
                ShareParams(
                  files: [xFile],
                  text: 'Appsy CRM CSV template',
                ),
              );
            },
            child: const Text('Download'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  List<String> _splitCsvLine(String line) {
    final values = <String>[];
    final buffer = StringBuffer();
    bool inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        inQuotes = !inQuotes;
        continue;
      }
      if (char == ',' && !inQuotes) {
        values.add(buffer.toString());
        buffer.clear();
        continue;
      }
      buffer.write(char);
    }
    values.add(buffer.toString());
    return values;
  }

  String _cell(List<String> cols, int index, {String fallback = ''}) {
    if (index < 0 || index >= cols.length) return fallback;
    return cols[index].trim();
  }

  String _normalizePhone(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 10) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  LeadStatus _parseStatus(String raw) {
    final normalized = raw.trim().toLowerCase().replaceAll(' ', '');
    for (final s in LeadStatus.values) {
      if (s.name.toLowerCase() == normalized) return s;
      if (s.label.toLowerCase().replaceAll(' ', '') == normalized) return s;
    }
    return LeadStatus.newLead;
  }

  Future<void> _editLead(Lead lead) async {
    final updated = await showDialog<Lead>(
      context: context,
      builder: (_) => AddLeadDialog(lead: lead),
    );

    if (updated != null) {
      if (_remoteMode) {
        final saved = await _leadRepository.updateLead(updated);
        setState(() {
          final index = leads.indexWhere((l) => l.id == lead.id);
          leads[index] = saved;
        });
      } else {
        setState(() {
          final index = leads.indexWhere((l) => l.id == lead.id);
          leads[index] = updated;
        });
        _saveLeads();
      }
    }
  }

  Future<void> _addFollowUpFromList(Lead lead) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const AddFollowUpDialog(),
    );

    if (result == null) return;

    final followUp = result['followUp'];
    final newStatus = result['status'];
    final projects = result['projects'];

    if (followUp is! FollowUp || newStatus is! LeadStatus) return;

    final now = DateTime.now();
    final updatedActivities = [
      ...lead.activities,
      LeadActivity(
        id: '${now.millisecondsSinceEpoch}-status',
        type: LeadActivityType.statusChanged,
        message: 'Status changed to ${newStatus.label}',
        createdAt: now,
      ),
      LeadActivity(
        id: '${now.millisecondsSinceEpoch}-followup',
        type: LeadActivityType.followUp,
        message: 'Follow-up scheduled: ${followUp.note}',
        createdAt: now,
      ),
    ];

    setState(() {
      final index = leads.indexWhere((l) => l.id == lead.id);
      if (index != -1) {
        final updated = lead.copyWith(
          status: newStatus,
          followUps: [...lead.followUps, followUp],
          activities: updatedActivities,
          projects: projects is List && projects.isNotEmpty
              ? projects.cast<String>()
              : lead.projects,
        );
        leads[index] = updated;
      }
    });
    if (_remoteMode) {
      final index = leads.indexWhere((l) => l.id == lead.id);
      if (index != -1) {
        final saved = await _leadRepository.updateLead(leads[index]);
        if (!mounted) return;
        setState(() => leads[index] = saved);
      }
    } else {
      _saveLeads();
    }
  }

  void _deleteLead(Lead lead) {
    if (!canDelete) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You do not have permission to delete.')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Lead'),
        content: const Text('Are you sure you want to delete this lead?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Future<Null> runDelete() async {
                if (_remoteMode) {
                  await _leadRepository.deleteLead(lead.id);
                }
                if (!mounted) return;
                setState(() => leads.remove(lead));
                if (!_remoteMode) _saveLeads();
                if (context.mounted) Navigator.pop(context);
              }
              runDelete();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadUiPrefs() async {
    final prefs = await SharedPreferences.getInstance();

    final viewRaw = prefs.getInt(_prefsViewFilterKey);
    if (viewRaw != null &&
        viewRaw >= 0 &&
        viewRaw < LeadViewFilter.values.length) {
      viewFilter = LeadViewFilter.values[viewRaw];
    }

    final sortRaw = prefs.getInt(_prefsSortKey);
    if (sortRaw != null &&
        sortRaw >= 0 &&
        sortRaw < LeadSortOrder.values.length) {
      sortOrder = LeadSortOrder.values[sortRaw];
    }

    if (mounted) setState(() {});
  }

  Future<void> _saveUiPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsViewFilterKey, viewFilter.index);
    await prefs.setInt(_prefsSortKey, sortOrder.index);
  }

  Future<void> _loadLeads() async {
    if (mounted) {
      setState(() {
        _loadingLeads = true;
        _leadsError = null;
      });
    }
    try {
      final loaded = await LeadStore.load();
      if (!mounted) return;
      setState(() {
        leads
          ..clear()
          ..addAll(loaded);
        _loadingLeads = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingLeads = false;
        _leadsError = error.toString();
      });
    }
  }

  Future<void> _saveLeads() => LeadStore.save(leads);

  Future<void> _applyUpdate(Lead updated) async {
    final i = leads.indexWhere((l) => l.id == updated.id);
    if (i == -1) return;
    setState(() => leads[i] = updated);
    try {
      if (_remoteMode) {
        await _leadRepository.updateLead(updated);
      } else {
        await _saveLeads();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save. Check your connection and retry.')));
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Widget _buildFilterChips() {
    int countFor(LeadViewFilter filter) {
      switch (filter) {
        case LeadViewFilter.todayNew:
          return _visibleLeads
              .where((l) => !isInactiveFinalStatus(l) && isNewToday(l))
              .length;
        case LeadViewFilter.pendingFollowUp:
          return _visibleLeads.where((l) {
            if (isInactiveFinalStatus(l)) return false;
            final now = DateTime.now();
            final hasScheduled = l.followUps.any(
              (f) => f.date.isAfter(now) || isSameDay(f.date, now),
            );
            return hasScheduled || isPendingNoFollowUp(l);
          }).length;
        case LeadViewFilter.overdueFollowUp:
          return _visibleLeads.where((l) {
            if (isInactiveFinalStatus(l)) return false;
            return hasOverdueFollowUp(l);
          }).length;
        case LeadViewFilter.siteVisit:
          return _visibleLeads
              .where((l) => l.status == LeadStatus.siteVisit)
              .length;
        case LeadViewFilter.booked:
          return _visibleLeads
              .where((l) => l.status == LeadStatus.booked)
              .length;
        case LeadViewFilter.all:
          return _visibleLeads.length;
      }
    }

    Widget chip(String label, LeadViewFilter filter) {
      final isSelected = viewFilter == filter;
      final count = countFor(filter);
      final showAlert = filter == LeadViewFilter.overdueFollowUp && count > 0;
      return ChoiceChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: showAlert
                    ? Colors.red
                    : (isSelected ? Colors.blueGrey : Colors.grey.shade300),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count.toString(),
                style: TextStyle(
                  fontSize: 11,
                  color: showAlert || isSelected
                      ? Colors.white
                      : Colors.black87,
                ),
              ),
            ),
          ],
        ),
        selected: isSelected,
        onSelected: (_) {
          setState(() => viewFilter = filter);
          _saveUiPrefs();
        },
        selectedColor: Colors.grey.shade200,
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip('All', LeadViewFilter.all),
          const SizedBox(width: 8),
          chip("Today", LeadViewFilter.todayNew),
          const SizedBox(width: 8),
          chip('Pending', LeadViewFilter.pendingFollowUp),
          const SizedBox(width: 8),
          chip('Overdue', LeadViewFilter.overdueFollowUp),
          const SizedBox(width: 8),
          chip('Site Visit', LeadViewFilter.siteVisit),
          const SizedBox(width: 8),
          chip('Booked', LeadViewFilter.booked),
        ],
      ),
    );
  }

  Widget _buildSortControl() {
    String label;
    switch (sortOrder) {
      case LeadSortOrder.overdueNewest:
        label = 'Overdue • Newest';
        break;
      case LeadSortOrder.newest:
        label = 'Newest';
        break;
      case LeadSortOrder.oldest:
        label = 'Oldest';
        break;
    }

    return PopupMenuButton<LeadSortOrder>(
      onSelected: (value) {
        setState(() => sortOrder = value);
        _saveUiPrefs();
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: LeadSortOrder.overdueNewest,
          child: Text('Overdue • Newest'),
        ),
        PopupMenuItem(value: LeadSortOrder.newest, child: Text('Newest')),
        PopupMenuItem(value: LeadSortOrder.oldest, child: Text('Oldest')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
          color: Colors.white,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sort, size: 16),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildAssignedFilterControl() {
    final names = <String>{
      ..._agents.map((a) => a.name).where((s) => s.trim().isNotEmpty),
    }.toList()
      ..sort();
    if (names.isEmpty) {
      names.addAll(
        _visibleLeads
            .map((l) => l.assignedTo)
            .where((s) => s.trim().isNotEmpty),
      );
      names.sort();
    }
    if (names.isEmpty) return const SizedBox.shrink();
    final safeValue =
        (selectedAssigned != null && names.contains(selectedAssigned))
        ? selectedAssigned
        : null;

    return DropdownButtonHideUnderline(
      child: DropdownButton<String?>(
        hint: const Text('Assigned'),
        value: safeValue,
        items: [
          const DropdownMenuItem(value: null, child: Text('All Assigned')),
          ...names.map((s) => DropdownMenuItem(value: s, child: Text(s))),
        ],
        onChanged: (v) => setState(() => selectedAssigned = v),
      ),
    );
  }

  Widget _buildMobileStatusFilterControl() {
    final safeValue = LeadStatus.values.contains(selectedStatus)
        ? selectedStatus
        : null;
    return DropdownButtonHideUnderline(
      child: DropdownButton<LeadStatus?>(
        isExpanded: true,
        hint: const Text('Status'),
        value: safeValue,
        items: [
          const DropdownMenuItem(value: null, child: Text('All Status')),
          ...LeadStatus.values.map(
            (s) => DropdownMenuItem(
              value: s,
              child: Text(s.label),
            ),
          ),
        ],
        onChanged: (v) => setState(() => selectedStatus = v),
      ),
    );
  }

  Widget _buildMobileSourceFilterControl() {
    final sources = <String>{
      ..._visibleLeads.map((l) => l.source).where((s) => s.trim().isNotEmpty),
    }.toList()
      ..sort();
    final safeValue =
        (selectedSource != null && sources.contains(selectedSource))
        ? selectedSource
        : null;
    return DropdownButtonHideUnderline(
      child: DropdownButton<String?>(
        isExpanded: true,
        hint: const Text('Source'),
        value: safeValue,
        items: [
          const DropdownMenuItem(value: null, child: Text('All Sources')),
          ...sources.map((s) => DropdownMenuItem(value: s, child: Text(s))),
        ],
        onChanged: (v) => setState(() => selectedSource = v),
      ),
    );
  }

  String _activeFilterLabel() {
    final parts = <String>[];

    switch (viewFilter) {
      case LeadViewFilter.todayNew:
        parts.add('Today');
        break;
      case LeadViewFilter.pendingFollowUp:
        parts.add('Pending');
        break;
      case LeadViewFilter.overdueFollowUp:
        parts.add('Overdue');
        break;
      case LeadViewFilter.siteVisit:
        parts.add('Site Visit');
        break;
      case LeadViewFilter.booked:
        parts.add('Booked');
        break;
      case LeadViewFilter.all:
        break;
    }

    if (selectedStatus != null) {
      parts.add('Status: ${selectedStatus!.label}');
    }
    if (selectedProject != null && selectedProject!.isNotEmpty) {
      parts.add('Project: $selectedProject');
    }
    if (selectedSource != null && selectedSource!.isNotEmpty) {
      parts.add('Source: $selectedSource');
    }
    if (selectedAssigned != null && selectedAssigned!.isNotEmpty) {
      parts.add('Assigned: $selectedAssigned');
    }

    switch (sortOrder) {
      case LeadSortOrder.overdueNewest:
        parts.add('Sort: Overdue • Newest');
        break;
      case LeadSortOrder.newest:
        parts.add('Sort: Newest');
        break;
      case LeadSortOrder.oldest:
        parts.add('Sort: Oldest');
        break;
    }

    if (parts.isEmpty) return 'Active: All';
    return 'Active: ${parts.join(' • ')}';
  }

  int _statusCount(LeadStatus status) {
    return _visibleLeads.where((l) => l.status == status).length;
  }

  Widget _buildLeadsTable() {
    final sources = <String>{
      ..._visibleLeads.map((l) => l.source).where((s) => s.trim().isNotEmpty),
    }.toList()
      ..sort();

    final projects = _allProjects;
    final safeStatus = LeadStatus.values.contains(selectedStatus)
        ? selectedStatus
        : null;
    final safeSource =
        (selectedSource != null && sources.contains(selectedSource))
        ? selectedSource
        : null;
    final safeProject =
        (selectedProject != null && projects.contains(selectedProject))
        ? selectedProject
        : null;

    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 24,
          headingRowHeight: 48,
          dataRowMinHeight: 56,
          dataRowMaxHeight: 64,
          columns: [
            const DataColumn(label: Text('Name')),
            const DataColumn(label: Text('Phone')),
            DataColumn(
              label: DropdownButtonHideUnderline(
                child: DropdownButton<String?>(
                  hint: const Text('Source'),
                  value: safeSource,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    ...sources.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                  ],
                  onChanged: (v) => setState(() => selectedSource = v),
                ),
              ),
            ),
            DataColumn(
              label: DropdownButtonHideUnderline(
                child: DropdownButton<String?>(
                  hint: const Text('Project'),
                  value: safeProject,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    ...projects.map((p) => DropdownMenuItem(value: p, child: Text(p))),
                  ],
                  onChanged: (v) => setState(() => selectedProject = v),
                ),
              ),
            ),
            const DataColumn(label: Text('Assigned')),
            DataColumn(
              label: DropdownButtonHideUnderline(
                child: DropdownButton<LeadStatus?>(
                  hint: const Text('Status'),
                  value: safeStatus,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    ...LeadStatus.values.map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text('${s.label} (${_statusCount(s)})'),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => selectedStatus = v),
                ),
              ),
            ),
            const DataColumn(label: Text('Actions')),
          ],
          rows: filteredLeads.map((lead) {
            return DataRow(
              cells: [
                DataCell(
                  Row(
                    children: [
                      InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => LeadDetailPage(
                                lead: lead,
                                onLeadUpdated: _applyUpdate,
                              ),
                            ),
                          );
                        },
                        child: Text(
                          lead.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.blueGrey,
                          ),
                        ),
                      ),
                      if (hasOverdueFollowUp(lead)) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Overdue',
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ),
                      ],
                      if (!hasOverdueFollowUp(lead) &&
                          isPendingNoFollowUp(lead)) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Pending',
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ),
                      ],
                      if (!hasOverdueFollowUp(lead) &&
                          !isPendingNoFollowUp(lead) &&
                          isNewToday(lead)) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blueGrey,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'New',
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                DataCell(Text(lead.phone)),
                DataCell(Text(lead.source)),
                DataCell(Text(lead.projects.isEmpty ? '-' : lead.projects.join(', '))),
                DataCell(Text(lead.assignedTo.isEmpty ? '-' : lead.assignedTo)),
                DataCell(Text(lead.status.label)),
                DataCell(
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') _editLead(lead);
                      if (value == 'followup') _addFollowUpFromList(lead);
                      if (value == 'delete') _deleteLead(lead);
                    },
                    itemBuilder: (_) {
                      return [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        const PopupMenuItem(
                          value: 'followup',
                          child: Text('Add Follow-up'),
                        ),
                        if (canDelete)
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
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        final isMobile = constraints.maxWidth < 700;

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24 : 16,
                vertical: 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LeadsActionBar(
                    searchController: searchController,
                    onSearchChanged: (v) => setState(() => searchQuery = v),
                    onAddLead: _addLead,
                    onImportCsv: _importLeadsFromCsv,
                    onDownloadCsvTemplate: _downloadCsvTemplate,
                    sortControl: _buildSortControl(),
                    isMobile: isMobile,
                  ),

                  const SizedBox(height: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Align(
                        alignment: isMobile
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        if (isMobile) _buildSortControl(),
                        if (isMobile) ...[
                          SizedBox(
                            width: isMobile ? 160 : 220,
                            child: _buildMobileStatusFilterControl(),
                          ),
                          SizedBox(
                            width: isMobile ? 160 : 220,
                            child: _buildMobileSourceFilterControl(),
                          ),
                        ] else ...[
                          _buildAssignedFilterControl(),
                        ],
                      ],
                    ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Colors.grey.shade200),
                          ),
                        ),
                        child: _buildFilterChips(),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _activeFilterLabel(),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(),

                  Expanded(
                    child: _loadingLeads
                        ? const Center(child: CircularProgressIndicator())
                        : _leadsError != null
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(_leadsError!),
                                    const SizedBox(height: 8),
                                    OutlinedButton(
                                      onPressed: _loadLeads,
                                      child: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              )
                            : filteredLeads.isEmpty
                                ? const Center(child: Text('No leads found'))
                                : isMobile
                                    ? ListView.separated(
                                        itemCount: filteredLeads.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(height: 12),
                                        itemBuilder: (_, index) {
                                          final lead = filteredLeads[index];
                                          final overdue =
                                              hasOverdueFollowUp(lead);
                                          final pending =
                                              isPendingNoFollowUp(lead);
                                          final isNew = isNewToday(lead);
                                          return LeadCard(
                                            lead: lead,
                                            overdue: overdue,
                                            pending: pending,
                                            isNew: isNew,
                                            onTap: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => LeadDetailPage(
                                                    lead: lead,
                                                    onLeadUpdated: _applyUpdate,
                                                  ),
                                                ),
                                              );
                                            },
                                            onEdit: () => _editLead(lead),
                                            onAddFollowUp:
                                                () => _addFollowUpFromList(lead),
                                            onDelete: canDelete
                                                ? () => _deleteLead(lead)
                                                : null,
                                          );
                                        },
                                      )
                                    : _buildLeadsTable(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
