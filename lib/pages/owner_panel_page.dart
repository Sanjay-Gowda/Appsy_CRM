import 'package:material_ui/material_ui.dart';

class OwnerPanelPage extends StatelessWidget {
  const OwnerPanelPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          _card(
            title: 'Configuration',
            subtitle: 'Company-wide settings, workflows, and defaults.',
            icon: Icons.settings_suggest,
          ),
          const SizedBox(height: 12),
          _card(
            title: 'Access Control',
            subtitle: 'Roles, permissions, and team-level visibility.',
            icon: Icons.admin_panel_settings,
          ),
          const SizedBox(height: 12),
          _card(
            title: 'Reporting',
            subtitle: 'Global performance, team progress, and lead quality.',
            icon: Icons.analytics,
          ),
        ],
      ),
    );
  }

  Widget _card({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
      ),
    );
  }
}

