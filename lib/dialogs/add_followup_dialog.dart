import 'package:material_ui/material_ui.dart';
import '../models/follow_up.dart';
import '../models/lead_status.dart';
import '../models/project.dart';
import '../models/constants.dart';
import '../utils/project_store.dart';
import '../widgets/project_manager_dialog.dart';

class AddFollowUpDialog extends StatefulWidget {
  final String? defaultNote;

  const AddFollowUpDialog({super.key, this.defaultNote});

  @override
  State<AddFollowUpDialog> createState() => _AddFollowUpDialogState();
}

class _AddFollowUpDialogState extends State<AddFollowUpDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController noteController = TextEditingController();

  late DateTime selectedDateTime;
  late LeadStatus selectedStatus;
  List<Project> availableProjects = [];
  List<String> selectedProjects = [];
  bool get _canManageProjects =>
      CurrentUser.role == UserRole.owner || CurrentUser.role == UserRole.manager;

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();
    selectedDateTime = DateTime(
      now.year,
      now.month,
      now.day + 1,
      now.hour,
      now.minute,
    );

    selectedStatus = LeadStatus.followUp;

    if (widget.defaultNote != null && widget.defaultNote!.isNotEmpty) {
      noteController.text = widget.defaultNote!;
    }
    _loadProjects();
  }

  Future<void> _loadProjects() async {
    final list = await ProjectStore.loadForUser(
      managerId: CurrentUser.id,
      role: CurrentUser.role,
    );
    if (!mounted) return;
    setState(() => availableProjects = list);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDateTime,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (picked != null) {
      setState(() {
        selectedDateTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          selectedDateTime.hour,
          selectedDateTime.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(selectedDateTime),
    );

    if (picked != null) {
      setState(() {
        selectedDateTime = DateTime(
          selectedDateTime.year,
          selectedDateTime.month,
          selectedDateTime.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final followUp = FollowUp(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      note: noteController.text.trim(),
      date: selectedDateTime,
      createdAt: DateTime.now(),
    );

    Navigator.pop(context, {
      'followUp': followUp,
      'status': selectedStatus,
      'projects': selectedProjects,
    });
  }

  @override
  Widget build(BuildContext context) {
    final safeStatus = LeadStatus.values.contains(selectedStatus)
        ? selectedStatus
        : LeadStatus.followUp;
    return AlertDialog(
      title: const Text('Add Follow-up'),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: noteController,
                maxLines: 3,
                validator: (v) =>
                    v == null || v.isEmpty ? 'Note is required' : null,
                decoration: const InputDecoration(
                  labelText: 'Follow-up note',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              _projectSelector(context),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        '${selectedDateTime.day}/${selectedDateTime.month}/${selectedDateTime.year}',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time),
                      label: Text(
                        '${selectedDateTime.hour.toString().padLeft(2, '0')}:${selectedDateTime.minute.toString().padLeft(2, '0')}',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<LeadStatus>(
                initialValue: safeStatus,
                decoration: const InputDecoration(
                  labelText: 'Lead Status',
                  border: OutlineInputBorder(),
                ),
                items: LeadStatus.values.map((status) {
                  return DropdownMenuItem(
                    value: status,
                    child: Text(status.label),
                  );
                }).toList(),
                onChanged: (v) {
                  if (v != null) setState(() => selectedStatus = v);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Add Follow-up')),
      ],
    );
  }

  Widget _projectSelector(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Interested Projects (optional)',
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

  @override
  void dispose() {
    noteController.dispose();
    super.dispose();
  }
}
