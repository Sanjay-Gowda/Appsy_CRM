import 'package:material_ui/material_ui.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lead.dart';
import '../models/lead_status.dart';
import '../models/lead_activity.dart';
import '../utils/project_store.dart';
import '../models/project.dart';
import '../models/constants.dart';
import '../widgets/project_manager_dialog.dart';
import '../models/agent.dart';
import '../utils/agent_store.dart';

class AddLeadDialog extends StatefulWidget {
  final Lead? lead;

  const AddLeadDialog({super.key, this.lead});

  @override
  State<AddLeadDialog> createState() => _AddLeadDialogState();
}

class _AddLeadDialogState extends State<AddLeadDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController nameController;
  late TextEditingController phoneController;
  late TextEditingController assignedController;
  late LeadStatus selectedStatus;
  String selectedSource = 'Website';
  String? selectedAgent;
  List<Agent> agents = [];
  final Set<String> _assignedSuggestions = {};
  final List<String> sourceOptions = [
    'Website',
    'Facebook',
    '99acres',
    'MagicBricks',
    'Referral',
    'Walk-in',
    'Other',
  ];
  List<Project> availableProjects = [];
  List<String> selectedProjects = [];
  bool get _canManageProjects =>
      CurrentUser.role == UserRole.owner || CurrentUser.role == UserRole.manager;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.lead?.name ?? '');
    phoneController = TextEditingController(text: widget.lead?.phone ?? '');
    assignedController =
        TextEditingController(text: widget.lead?.assignedTo ?? '');
    selectedStatus = widget.lead?.status ?? LeadStatus.newLead;
    selectedSource = widget.lead?.source ?? 'Website';
    final initialAssigned = widget.lead?.assignedTo.trim() ?? '';
    selectedAgent = initialAssigned.isEmpty ? null : initialAssigned;
    selectedProjects = [...(widget.lead?.projects ?? [])];
    _loadProjects();
    _loadAgents();
    _loadAssignedSuggestions();
    if (CurrentUser.role == UserRole.executive && selectedAgent == null) {
      selectedAgent = CurrentUser.name;
    }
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
    final list = CurrentUser.role == UserRole.owner
        ? await AgentStore.loadAll()
        : await AgentStore.loadForUser(
            role: CurrentUser.role,
            userId: CurrentUser.id,
            team: CurrentUser.team,
            teamId: CurrentUser.teamId,
          );
    if (!mounted) return;
    setState(() => agents = list);
  }

  Future<void> _loadAssignedSuggestions() async {
    const key = 'appsy_leads_v1';
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final names = decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .map((e) => (e['assignedTo'] ?? '').toString().trim())
          .where((v) => v.isNotEmpty)
          .toSet();
      if (!mounted) return;
      setState(() {
        _assignedSuggestions
          ..clear()
          ..addAll(names);
      });
    } catch (_) {
      // keep fallback empty
    }
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final now = DateTime.now();
      final isEdit = widget.lead != null;

      final activities = isEdit
          ? widget.lead!.activities
          : [
              LeadActivity(
                id: now.millisecondsSinceEpoch.toString(),
                type: LeadActivityType.created,
                message: 'Lead created',
                createdAt: now,
              ),
            ];

      final lead = Lead(
        id: widget.lead?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        name: nameController.text.trim(),
        phone: phoneController.text.trim(),
        source: selectedSource,
        assignedTo: selectedAgent ?? assignedController.text.trim(),
        status: selectedStatus,
        followUps: widget.lead?.followUps ?? [],
        activities: activities,
        projects: selectedProjects,
        createdAt: widget.lead?.createdAt ?? DateTime.now(),
      );

      Navigator.pop(context, lead);
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    assignedController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.lead != null;
    final safeSource = sourceOptions.contains(selectedSource)
        ? selectedSource
        : sourceOptions.first;
    final safeStatus = LeadStatus.values.contains(selectedStatus)
        ? selectedStatus
        : LeadStatus.newLead;

    return AlertDialog(
      title: Text(isEdit ? 'Edit Lead' : 'Add Lead'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTextField(
              controller: nameController,
              label: 'Name',
              validator: (v) =>
                  v == null || v.isEmpty ? 'Name is required' : null,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: phoneController,
              label: 'Phone',
              keyboardType: TextInputType.phone,
              validator: (v) => v == null || v.length != 10
                  ? 'Enter valid phone number'
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: safeSource,
              decoration: const InputDecoration(
                labelText: 'Lead Source',
                border: OutlineInputBorder(),
              ),
              items: sourceOptions
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => selectedSource = v);
              },
            ),
            const SizedBox(height: 12),
            Builder(
              builder: (_) {
                final executiveNames = agents
                    .where((a) {
                      final role = a.role.trim().toLowerCase();
                      return role == 'executive' || role == 'manager';
                    })
                    .map((a) => a.name.trim())
                    .where((name) => name.isNotEmpty)
                    .toSet()
                    .toList();
                executiveNames.addAll(_assignedSuggestions);
                executiveNames.sort();
                if (selectedAgent != null &&
                    selectedAgent!.isNotEmpty &&
                    !executiveNames.contains(selectedAgent)) {
                  executiveNames.insert(0, selectedAgent!);
                }
                final safeAgent = selectedAgent != null &&
                        executiveNames.contains(selectedAgent)
                    ? selectedAgent
                    : null;

                return DropdownButtonFormField<String>(
                  initialValue: safeAgent,
                  decoration: const InputDecoration(
                    labelText: 'Assigned To (manager/executive)',
                    border: OutlineInputBorder(),
                    helperText: 'If empty, add team members in Agents tab.',
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Unassigned')),
                    ...executiveNames.map(
                      (name) => DropdownMenuItem(value: name, child: Text(name)),
                    ),
                  ],
                  onChanged: CurrentUser.role == UserRole.executive
                      ? null
                      : (v) => setState(() => selectedAgent = v),
                );
              },
            ),
            const SizedBox(height: 12),
            _projectSelector(context),
            const SizedBox(height: 12),

            DropdownButtonFormField<LeadStatus>(
              initialValue: safeStatus,
              decoration: const InputDecoration(
                labelText: 'Status',
                border: OutlineInputBorder(),
              ),
              items: LeadStatus.values.map((status) {
                return DropdownMenuItem(
                  value: status,
                  child: Text(status.label),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => selectedStatus = value);
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: Text(isEdit ? 'Save' : 'Add'),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _projectSelector(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Projects',
        border: OutlineInputBorder(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (selectedProjects.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: selectedProjects.map((p) {
                return Chip(
                  label: Text(p),
                  onDeleted: () {
                    setState(() => selectedProjects.remove(p));
                  },
                );
              }).toList(),
            )
          else
            const Text('Select projects', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => _openProjectPicker(context),
                icon: const Icon(Icons.apartment_outlined, size: 18),
                label: const Text('Choose Projects'),
              ),
              if (_canManageProjects) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () async {
                    await showProjectManagerDialog(
                      context: context,
                      role: CurrentUser.role,
                      managerId: CurrentUser.id,
                      onChanged: _loadProjects,
                    );
                  },
                  child: const Text('Manage'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openProjectPicker(BuildContext context) async {
    final temp = [...selectedProjects];

    await showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) {
          return AlertDialog(
            title: const Text('Projects'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (availableProjects.isNotEmpty)
                    SizedBox(
                      height: 200,
                      child: ListView(
                        children: availableProjects.map((p) {
                          final checked = temp.contains(p.name);
                          return CheckboxListTile(
                            value: checked,
                            title: Text(p.name),
                            onChanged: (v) {
                              setLocal(() {
                                if (v == true) {
                                  temp.add(p.name);
                                } else {
                                  temp.remove(p.name);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    )
                  else
                    const Text('No projects yet'),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  selectedProjects = temp.toList();
                  if (mounted) setState(() {});
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Done'),
              ),
            ],
          );
        },
      ),
    );
  }
}
