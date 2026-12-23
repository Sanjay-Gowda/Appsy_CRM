import 'package:material_ui/material_ui.dart';
import '../core/permissions.dart';
import '../models/agent.dart';
import '../models/constants.dart';
import '../models/team.dart';
import '../utils/agent_store.dart';
import '../utils/team_store.dart';

class AgentsPage extends StatefulWidget {
  const AgentsPage({super.key});

  @override
  State<AgentsPage> createState() => _AgentsPageState();
}

class _AgentsPageState extends State<AgentsPage> {
  final List<Agent> _agents = [];
  List<Team> _teams = [];
  String? _inviteError;

  bool get canManage => Permissions.canManageAgents(CurrentUser.role);

  @override
  void initState() {
    super.initState();
    _loadAgents();
    _loadTeams();
  }

  Future<void> _loadAgents() async {
    final list = await AgentStore.loadAll();
    if (!mounted) return;
    setState(() {
      _agents
        ..clear()
        ..addAll(list);
    });
  }

  Future<void> _loadTeams() async {
    await TeamStore.ensureTeamExists(CurrentUser.team);
    final teams = await TeamStore.loadAll();
    if (!mounted) return;
    setState(() {
      _teams = teams;
    });
  }

  Future<void> _addAgent() async {
    if (!canManage) return;
    setState(() => _inviteError = null);

    final nameController = TextEditingController();
    final emailController = TextEditingController();
    String role = 'executive';
    if (_teams.isEmpty) {
      await _loadTeams();
    }
    if (!mounted) return;
    final managerTeams = _teams
        .where(
          (t) =>
              t.id == CurrentUser.teamId ||
              t.name.trim().toLowerCase() ==
                  CurrentUser.team.trim().toLowerCase(),
        )
        .toList();
    final selectableTeams = CurrentUser.role == UserRole.owner
        ? _teams
        : (managerTeams.isEmpty ? _teams : managerTeams);
    String selectedTeamId = CurrentUser.teamId;
    if (!selectableTeams.any((t) => t.id == selectedTeamId) &&
        selectableTeams.isNotEmpty) {
      selectedTeamId = selectableTeams.first.id;
    }

    await showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) {
          return AlertDialog(
            title: const Text('Add Agent'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailController,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(
                      labelText: 'Role',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'manager',
                        child: Text('Manager'),
                      ),
                      DropdownMenuItem(
                        value: 'executive',
                        child: Text('Executive'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setLocal(() => role = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedTeamId,
                    decoration: const InputDecoration(
                      labelText: 'Team',
                      border: OutlineInputBorder(),
                    ),
                    items: selectableTeams
                        .map(
                          (t) => DropdownMenuItem(
                            value: t.id,
                            child: Text(t.name),
                          ),
                        )
                        .toList(),
                    onChanged: CurrentUser.role == UserRole.owner
                        ? (v) {
                            setLocal(
                              () => selectedTeamId = v ?? selectedTeamId,
                            );
                          }
                        : null,
                  ),
                  if (_inviteError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _inviteError!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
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
                  final name = nameController.text.trim();
                  final email = emailController.text.trim();
                  if (name.isEmpty || email.isEmpty) {
                    setLocal(
                      () => _inviteError = 'Name and email are required.',
                    );
                    return;
                  }
                  final selectedTeam = selectableTeams.firstWhere(
                    (t) => t.id == selectedTeamId,
                    orElse: () => Team(
                      id: TeamStore.normalizeId(CurrentUser.team),
                      name: CurrentUser.team,
                    ),
                  );
                  setLocal(() => _inviteError = null);
                  try {
                    await AgentStore.inviteAgent(
                      email: email,
                      name: name,
                      role: role,
                      teamId: selectedTeam.id,
                    );
                    await _loadAgents();
                    if (context.mounted) Navigator.pop(context);
                  } catch (error) {
                    setLocal(() {
                      _inviteError = 'Invitation failed: $error';
                    });
                  }
                },
                child: const Text('Invite'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 700;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Agents',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
              if (canManage)
                Row(
                  children: [
                    if (CurrentUser.role == UserRole.owner)
                      OutlinedButton.icon(
                        onPressed: _manageTeams,
                        icon: const Icon(Icons.apartment),
                        label: const Text('Teams'),
                      ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _addAgent,
                      icon: const Icon(Icons.add),
                      label: const Text('Add Agent'),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _agents.isEmpty
                ? const Center(child: Text('No agents yet'))
                : isMobile
                ? ListView.separated(
                    itemCount: _agents.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final a = _agents[index];
                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.grey.shade200),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('Role: ${a.role}'),
                              Text('Team: ${a.team}'),
                            ],
                          ),
                        ),
                      );
                    },
                  )
                : _agentsTable(),
          ),
        ],
      ),
    );
  }

  Future<void> _manageTeams() async {
    final teamController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) {
          return AlertDialog(
            title: const Text('Manage Teams'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_teams.isNotEmpty)
                    SizedBox(
                      height: 220,
                      child: ListView.builder(
                        itemCount: _teams.length,
                        itemBuilder: (_, i) {
                          final t = _teams[i];
                          return ListTile(
                            title: Text(t.name),
                            subtitle: Text(t.id),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete),
                              onPressed: () async {
                                await TeamStore.removeTeam(t.id);
                                final updated = await TeamStore.loadAll();
                                setLocal(() => _teams = updated);
                                if (mounted) setState(() => _teams = updated);
                              },
                            ),
                          );
                        },
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('No teams yet'),
                    ),
                  TextField(
                    controller: teamController,
                    decoration: const InputDecoration(
                      labelText: 'Team name',
                      border: OutlineInputBorder(),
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
              ElevatedButton(
                onPressed: () async {
                  final name = teamController.text.trim();
                  if (name.isEmpty) return;
                  await TeamStore.addTeam(name);
                  final updated = await TeamStore.loadAll();
                  teamController.clear();
                  setLocal(() => _teams = updated);
                  if (mounted) setState(() => _teams = updated);
                },
                child: const Text('Add'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _agentsTable() {
    return SingleChildScrollView(
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Name')),
          DataColumn(label: Text('Role')),
          DataColumn(label: Text('Team')),
        ],
        rows: _agents
            .map(
              (a) => DataRow(
                cells: [
                  DataCell(Text(a.name)),
                  DataCell(Text(a.role)),
                  DataCell(Text(a.team)),
                ],
              ),
            )
            .toList(),
      ),
    );
  }
}
