import 'package:material_ui/material_ui.dart';
import '../models/lead.dart';
import '../models/lead_status.dart';
import '../dialogs/add_followup_dialog.dart';
import '../models/follow_up.dart';
import '../models/lead_activity.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/phone.dart';

class LeadDetailPage extends StatefulWidget {
  final Lead lead;
  final ValueChanged<Lead> onLeadUpdated;

  const LeadDetailPage({
    super.key,
    required this.lead,
    required this.onLeadUpdated,
  });

  @override
  State<LeadDetailPage> createState() => _LeadDetailPageState();
}

class _LeadDetailPageState extends State<LeadDetailPage> {
  late Lead _lead;
  static const String _defaultWhatsAppMessage =
      'Hi {name}, thanks for your interest. Sharing details shortly.';
  final List<Map<String, String>> _waTemplates = [
    {
      'label': 'Intro',
      'body': 'Hi {name}, thanks for your interest. Sharing details shortly.',
    },
    {
      'label': 'Follow-up',
      'body':
          'Hi {name}, following up on our discussion. Are you available today?',
    },
    {
      'label': 'Site Visit',
      'body': 'Hi {name}, are you available for a site visit this week?',
    },
  ];

  @override
  void initState() {
    super.initState();
    _lead = widget.lead;
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    final client = Supabase.instance.client;
    try {
      final rows = await client
          .from('message_templates')
          .select('name, body')
          .order('name');
      final parsed = rows
          .map((e) => {
                'label': e['name'].toString(),
                'body': e['body'].toString(),
              })
          .where((e) => e['label']!.isNotEmpty && e['body']!.isNotEmpty)
          .toList();
      if (parsed.isEmpty) return;
      if (!mounted) return;
      setState(() {
        _waTemplates
          ..clear()
          ..addAll(parsed);
      });
    } catch (_) {
      // ignore bad data
    }
  }

  Future<void> _saveTemplates() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    final profile = await client
        .from('profiles')
        .select('company_id')
        .eq('id', user.id)
        .single();
    await client.from('message_templates').delete().eq(
          'company_id',
          profile['company_id'],
        );
    await client.from('message_templates').insert(
          _waTemplates
              .map((template) => {
                    'company_id': profile['company_id'],
                    'name': template['label'],
                    'body': template['body'],
                    'created_by': user.id,
                  })
              .toList(),
        );
  }

  Future<void> _addFollowUp() async {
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
      ..._lead.activities,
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
      _lead = _lead.copyWith(
        status: newStatus,
        followUps: [..._lead.followUps, followUp],
        activities: updatedActivities,
        projects: projects is List && projects.isNotEmpty
            ? projects.cast<String>()
            : _lead.projects,
      );
    });

    widget.onLeadUpdated(_lead);
  }

  void _logCall() {
    final now = DateTime.now();
    final updatedActivities = [
      ..._lead.activities,
      LeadActivity(
        id: '${now.millisecondsSinceEpoch}-call',
        type: LeadActivityType.call,
        message: 'Call logged',
        createdAt: now,
      ),
    ];

    setState(() {
      _lead = _lead.copyWith(activities: updatedActivities);
    });

    widget.onLeadUpdated(_lead);
  }

  FollowUp? _getNextFollowUp(List<FollowUp> followUps) {
    if (followUps.isEmpty) return null;

    final now = DateTime.now();

    final sorted = [...followUps]
      ..sort((a, b) {
        final aDiff = a.date.difference(now).inMinutes;
        final bDiff = b.date.difference(now).inMinutes;

        if (aDiff >= 0 && bDiff < 0) return -1;
        if (aDiff < 0 && bDiff >= 0) return 1;
        if (aDiff >= 0 && bDiff >= 0) return aDiff.compareTo(bDiff);

        return bDiff.compareTo(aDiff);
      });

    return sorted.first;
  }

  void _logNote(String message, LeadActivityType type) {
    final now = DateTime.now();
    final updatedActivities = [
      ..._lead.activities,
      LeadActivity(
        id: '${now.millisecondsSinceEpoch}-note',
        type: type,
        message: message,
        createdAt: now,
      ),
    ];
    setState(() {
      _lead = _lead.copyWith(activities: updatedActivities);
    });
    widget.onLeadUpdated(_lead);
  }

  void _applyFollowUp(
    FollowUp followUp,
    LeadStatus newStatus, {
    List<String>? projects,
  }) {
    final now = DateTime.now();
    final updatedActivities = [
      ..._lead.activities,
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
      _lead = _lead.copyWith(
        status: newStatus,
        followUps: [..._lead.followUps, followUp],
        activities: updatedActivities,
        projects: (projects != null && projects.isNotEmpty)
            ? projects
            : _lead.projects,
      );
    });

    widget.onLeadUpdated(_lead);
  }

  Future<void> _openWhatsAppPrefilled() async {
    final choice = await _pickWhatsAppTemplate();
    if (choice == null) return;

    final label = choice['label'] ?? 'Template';
    final template = choice['body'] ?? _defaultWhatsAppMessage;
    final msg = template.replaceAll('{name}', _lead.name);
    final intl = internationalPhone(_lead.phone);
    final encoded = Uri.encodeComponent(msg);
    final uri = Uri.parse('https://wa.me/$intl?text=$encoded');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
    _logNote('WhatsApp: $label', LeadActivityType.whatsapp);
    await _promptFollowUpAfterWhatsApp(label);
  }

  Future<Map<String, String>?> _pickWhatsAppTemplate() async {
    return showDialog<Map<String, String>>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('WhatsApp Template'),
        content: SizedBox(
          width: 420,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: _waTemplates.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final t = _waTemplates[index];
              return ListTile(
                title: Text(t['label'] ?? 'Template'),
                subtitle: Text(
                  (t['body'] ?? '').replaceAll('{name}', _lead.name),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(context, t),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _manageTemplates();
            },
            child: const Text('Manage'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  Future<void> _manageTemplates() async {
    final labelController = TextEditingController();
    final bodyController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              title: const Text('WhatsApp Templates'),
              content: SizedBox(
                width: 480,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 240,
                      child: ListView.builder(
                        itemCount: _waTemplates.length,
                        itemBuilder: (_, index) {
                          final t = _waTemplates[index];
                          return ListTile(
                            title: Text(t['label'] ?? ''),
                            subtitle: Text(
                              t['body'] ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit),
                                  onPressed: () {
                                    labelController.text = t['label'] ?? '';
                                    bodyController.text = t['body'] ?? '';
                                    _showTemplateEditor(
                                      labelController,
                                      bodyController,
                                      onSave: (label, body) {
                                        setLocal(() {
                                          _waTemplates[index] = {
                                            'label': label,
                                            'body': body,
                                          };
                                        });
                                        _saveTemplates();
                                      },
                                    );
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete),
                                  onPressed: () {
                                    setLocal(() {
                                      _waTemplates.removeAt(index);
                                    });
                                    _saveTemplates();
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          labelController.clear();
                          bodyController.clear();
                          _showTemplateEditor(
                            labelController,
                            bodyController,
                            onSave: (label, body) {
                              setLocal(() {
                                _waTemplates.add({
                                  'label': label,
                                  'body': body,
                                });
                              });
                              _saveTemplates();
                            },
                          );
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Add Template'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showTemplateEditor(
    TextEditingController labelController,
    TextEditingController bodyController, {
    required void Function(String label, String body) onSave,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Template'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelController,
                decoration: const InputDecoration(labelText: 'Label'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bodyController,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Message'),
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
            onPressed: () {
              final label = labelController.text.trim();
              final body = bodyController.text.trim();
              if (label.isEmpty || body.isEmpty) return;
              onSave(label, body);
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _promptFollowUpAfterWhatsApp(String label) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => AddFollowUpDialog(defaultNote: 'WhatsApp: $label'),
    );

    if (result == null) return;

    final followUp = result['followUp'];
    final newStatus = result['status'];
    final projects = result['projects'];

    if (followUp is! FollowUp || newStatus is! LeadStatus) return;

    _applyFollowUp(
      followUp,
      newStatus,
      projects: projects is List ? projects.cast<String>() : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lead Details'),
        actions: [
          IconButton(icon: const Icon(Icons.add_task), onPressed: _addFollowUp),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 900;

          if (isDesktop) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _LeadInfoCard(
                      lead: _lead,
                      onLogCall: _logCall,
                      onWhatsApp: _openWhatsAppPrefilled,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: _FollowUpTimeline(
                      lead: _lead,
                      onAdd: _addFollowUp,
                      useInternalScroll: true,
                    ),
                  ),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_getNextFollowUp(_lead.followUps) != null)
                  _NextFollowUpBanner(
                    followUp: _getNextFollowUp(_lead.followUps)!,
                  ),
                const SizedBox(height: 10),
                _LeadInfoCard(
                  lead: _lead,
                  onLogCall: _logCall,
                  onWhatsApp: _openWhatsAppPrefilled,
                  compact: true,
                ),
                const SizedBox(height: 10),
                _FollowUpTimeline(
                  lead: _lead,
                  onAdd: _addFollowUp,
                  useInternalScroll: false,
                  compact: true,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LeadInfoCard extends StatelessWidget {
  final Lead lead;
  final VoidCallback onLogCall;
  final VoidCallback onWhatsApp;
  final bool compact;

  const _LeadInfoCard({
    required this.lead,
    required this.onLogCall,
    required this.onWhatsApp,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    lead.name,
                    style: TextStyle(
                      fontSize: compact ? 18 : 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                _StatusPill(status: lead.status),
              ],
            ),
            SizedBox(height: compact ? 10 : 14),
            _phoneRow(context, lead.phone),
            const SizedBox(height: 8),
            _LeadActions(
              phone: lead.phone,
              name: lead.name,
              onLogCall: onLogCall,
              onWhatsApp: onWhatsApp,
              compact: compact,
            ),
            SizedBox(height: compact ? 8 : 12),
            if (lead.source.isNotEmpty)
              _infoRow(Icons.public, lead.source),
            if (lead.assignedTo.isNotEmpty) ...[
              const SizedBox(height: 6),
              _infoRow(Icons.person, lead.assignedTo),
            ],
            SizedBox(height: compact ? 8 : 12),
            if (lead.projects.isNotEmpty) ...[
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
              SizedBox(height: compact ? 8 : 12),
            ],
            _infoRow(Icons.calendar_today, _formatDate(lead.createdAt)),
            SizedBox(height: compact ? 10 : 16),
            Divider(color: Colors.grey.shade200, height: 24),
            if (lead.followUps.isNotEmpty)
              _NextFollowUpHighlight(followUp: _pickNext(lead.followUps)),
          ],
        ),
      ),
    );
  }

  FollowUp _pickNext(List<FollowUp> followUps) {
    final now = DateTime.now();
    final sorted = [...followUps]
      ..sort((a, b) {
        final aDiff = a.date.difference(now).inMinutes;
        final bDiff = b.date.difference(now).inMinutes;

        if (aDiff >= 0 && bDiff < 0) return -1;
        if (aDiff < 0 && bDiff >= 0) return 1;
        if (aDiff >= 0 && bDiff >= 0) return aDiff.compareTo(bDiff);

        return bDiff.compareTo(aDiff);
      });

    return sorted.first;
  }

  Widget _infoRow(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Text(value, style: const TextStyle(fontSize: 14)),
      ],
    );
  }

  Widget _phoneRow(BuildContext context, String phone) {
    return Row(
      children: [
        Icon(Icons.phone, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Text(phone, style: const TextStyle(fontSize: 14)),
      ],
    );
  }

  static String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

class _StatusPill extends StatelessWidget {
  final LeadStatus status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        status.label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _LeadActions extends StatelessWidget {
  final String phone;
  final String name;
  final VoidCallback onLogCall;
  final VoidCallback onWhatsApp;
  final bool compact;

  const _LeadActions({
    required this.phone,
    required this.name,
    required this.onLogCall,
    required this.onWhatsApp,
    this.compact = false,
  });

  String _digitsOnly(String input) {
    return input.replaceAll(RegExp(r'[^0-9]'), '');
  }

  Future<void> _launch(Uri uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    final digits = _digitsOnly(phone);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 10 : 18),
    );

    return Wrap(
      spacing: compact ? 8 : 10,
      runSpacing: 8,
      children: [
        if (!isDesktop)
          OutlinedButton.icon(
            onPressed: () async {
              await _launch(Uri.parse('tel:$digits'));
              onLogCall();
            },
            icon: const Icon(Icons.call, size: 18),
            label: const Text('Call'),
            style: OutlinedButton.styleFrom(
              shape: shape,
              minimumSize: compact ? const Size(76, 36) : null,
              padding: compact
                  ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
                  : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          ),
        OutlinedButton.icon(
          onPressed: onWhatsApp,
          icon: const Icon(Icons.chat, size: 18),
          label: const Text('WhatsApp'),
          style: OutlinedButton.styleFrom(
            shape: shape,
            minimumSize: compact ? const Size(104, 36) : null,
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
                : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () {
            final vCard = [
              'BEGIN:VCARD',
              'VERSION:3.0',
              'FN:$name',
              'TEL;TYPE=CELL:$digits',
              'END:VCARD',
            ].join('\n');
            SharePlus.instance.share(
              ShareParams(text: vCard, subject: 'Lead Contact'),
            );
          },
          icon: const Icon(Icons.share, size: 18),
          label: const Text('Share'),
          style: OutlinedButton.styleFrom(
            shape: shape,
            minimumSize: compact ? const Size(84, 36) : null,
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
                : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () {
            final data = ClipboardData(text: digits);
            Clipboard.setData(data);
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Phone copied')));
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copy'),
          style: OutlinedButton.styleFrom(
            shape: shape,
            minimumSize: compact ? const Size(80, 36) : null,
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
                : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
        ),
        OutlinedButton.icon(
          onPressed: onLogCall,
          icon: const Icon(Icons.history, size: 18),
          label: const Text('Log'),
          style: OutlinedButton.styleFrom(
            shape: shape,
            minimumSize: compact ? const Size(72, 36) : null,
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
                : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
        ),
      ],
    );
  }
}

class _NextFollowUpBanner extends StatelessWidget {
  final FollowUp followUp;

  const _NextFollowUpBanner({required this.followUp});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isOverdue = followUp.date.isBefore(now);

    final bgColor = isOverdue ? Colors.red.shade50 : Colors.blueGrey.shade50;
    final iconColor = isOverdue ? Colors.red : Colors.blueGrey;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: iconColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            isOverdue ? Icons.warning_amber : Icons.schedule,
            color: iconColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isOverdue
                  ? 'Overdue follow-up: ${followUp.note}'
                  : 'Next follow-up: ${followUp.note}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            _formatDateTime(followUp.date),
            style: TextStyle(color: iconColor, fontSize: 12),
          ),
        ],
      ),
    );
  }

  static String _formatDateTime(DateTime dt) {
    return '${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

class _FollowUpTimeline extends StatelessWidget {
  final Lead lead;
  final VoidCallback onAdd;
  final bool useInternalScroll;
  final bool compact;

  const _FollowUpTimeline({
    required this.lead,
    required this.onAdd,
    required this.useInternalScroll,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final items = <_TimelineItem>[];

    for (final act in lead.activities) {
      items.add(
        _TimelineItem(
          date: act.createdAt,
          title: act.message,
          subtitle: _formatDateTime(act.createdAt),
          kind: act.type == LeadActivityType.statusChanged
              ? _TimelineKind.status
              : act.type == LeadActivityType.call
              ? _TimelineKind.call
              : act.type == LeadActivityType.whatsapp
              ? _TimelineKind.whatsapp
              : _TimelineKind.note,
        ),
      );
    }

    for (final f in lead.followUps) {
      items.add(
        _TimelineItem(
          date: f.date,
          title: 'Follow-up: ${f.note}',
          subtitle: _formatDateTime(f.date),
          kind: _TimelineKind.followUp,
        ),
      );
    }

    items.sort((a, b) => b.date.compareTo(a.date));

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Activity',
                  style: TextStyle(
                    fontSize: compact ? 16 : 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Follow-up'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'No activity yet',
                  style: TextStyle(color: Colors.grey),
                ),
              )
            else if (useInternalScroll)
              Expanded(
                child: ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, index) {
                    return _TimelineItemView(item: items[index]);
                  },
                ),
              )
            else
              ListView.builder(
                itemCount: items.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (_, index) {
                  return _TimelineItemView(item: items[index]);
                },
              ),
          ],
        ),
      ),
    );
  }
}

enum _TimelineKind { followUp, status, note, call, whatsapp }

class _TimelineItem {
  final DateTime date;
  final String title;
  final String subtitle;
  final _TimelineKind kind;

  _TimelineItem({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.kind,
  });
}

class _TimelineItemView extends StatelessWidget {
  final _TimelineItem item;

  const _TimelineItemView({required this.item});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isOverdue = item.date.isBefore(now);
    final isToday = _isSameDay(item.date, now);

    Color bg;
    Color dot;

    if (isOverdue) {
      bg = Colors.red.shade50;
      dot = Colors.red;
    } else if (isToday) {
      bg = Colors.orange.shade50;
      dot = Colors.orange;
    } else {
      bg = Colors.grey.shade100;
      dot = Colors.grey;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              Container(width: 2, height: 36, color: Colors.grey.shade300),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _kindLabel(item.kind),
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.subtitle,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String _kindLabel(_TimelineKind kind) {
    switch (kind) {
      case _TimelineKind.followUp:
        return 'FOLLOW-UP';
      case _TimelineKind.status:
        return 'STATUS';
      case _TimelineKind.call:
        return 'CALL';
      case _TimelineKind.whatsapp:
        return 'WHATSAPP';
      case _TimelineKind.note:
        return 'NOTE';
    }
  }
}

String _formatDateTime(DateTime dt) {
  return '${dt.day}/${dt.month}/${dt.year} • ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}

class _NextFollowUpHighlight extends StatelessWidget {
  final FollowUp followUp;

  const _NextFollowUpHighlight({required this.followUp});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.yellow.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.alarm, color: Colors.orange),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Next Follow-up:\n${followUp.note}\n${_formatDateTime(followUp.date)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDateTime(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} • ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
