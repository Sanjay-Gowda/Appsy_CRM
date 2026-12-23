import 'package:material_ui/material_ui.dart';
import '../models/project.dart';
import '../models/constants.dart';
import '../utils/project_store.dart';

Future<void> showProjectManagerDialog({
  required BuildContext context,
  required UserRole role,
  required String managerId,
  required VoidCallback onChanged,
}) async {
  final controller = TextEditingController();
  ProjectScope scope =
      role == UserRole.owner ? ProjectScope.global : ProjectScope.team;

  List<Project> projects = await ProjectStore.loadForUser(
    managerId: managerId,
    role: role,
  );

  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setLocal) {
        return AlertDialog(
          title: const Text('Manage Projects'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (role == UserRole.owner)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<ProjectScope>(
                      segments: const [
                        ButtonSegment(
                          value: ProjectScope.global,
                          label: Text('Global'),
                        ),
                        ButtonSegment(
                          value: ProjectScope.team,
                          label: Text('Team'),
                        ),
                      ],
                      selected: {scope},
                      onSelectionChanged: (v) {
                        setLocal(() => scope = v.first);
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                if (projects.isNotEmpty)
                  SizedBox(
                    height: 220,
                    child: ListView.builder(
                      itemCount: projects.length,
                      itemBuilder: (_, index) {
                        final p = projects[index];
                        final canDelete = role == UserRole.owner ||
                            (p.scope == ProjectScope.team &&
                                p.managerId == managerId);
                        return ListTile(
                          title: Text(p.name),
                          subtitle: Text(
                            p.scope == ProjectScope.global
                                ? 'Global'
                                : 'Team',
                          ),
                          trailing: canDelete
                              ? IconButton(
                                  icon: const Icon(Icons.delete),
                                  onPressed: () async {
                                    projects =
                                        await ProjectStore.removeProject(p);
                                    projects = await ProjectStore.loadForUser(
                                      managerId: managerId,
                                      role: role,
                                    );
                                    setLocal(() {});
                                  },
                                )
                              : null,
                        );
                      },
                    ),
                  )
                else
                  const Text('No projects yet'),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  decoration: const InputDecoration(
                    labelText: 'Add project',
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
            TextButton(
              onPressed: () async {
                final value = controller.text.trim();
                if (value.isEmpty) return;
                await ProjectStore.addProject(
                  name: value,
                  scope: scope,
                  managerId: scope == ProjectScope.team ? managerId : null,
                );
                projects = await ProjectStore.loadForUser(
                  managerId: managerId,
                  role: role,
                );
                controller.clear();
                setLocal(() {});
                onChanged();
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    ),
  );
}
