import 'package:material_ui/material_ui.dart';
import '../models/constants.dart';

class Sidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final VoidCallback? onLogout;

  const Sidebar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    this.onLogout,
  });

  Widget _item({
    required IconData icon,
    required String label,
    required int index,
    required bool selected,
  }) {
    return InkWell(
      onTap: () => onItemSelected(index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        color: selected ? Colors.grey.shade100 : Colors.transparent,
        child: Row(
          children: [
            Icon(icon, color: selected ? Colors.blue : Colors.grey.shade700),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.black : Colors.grey.shade700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      color: Colors.white,
      child: Column(
        children: [
          // Logo / header
          Container(
            height: 80,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: const Text(
              'Appsy',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          const Divider(height: 1),

          // Items
          _item(
            icon: Icons.dashboard,
            label: 'Dashboard',
            index: 0,
            selected: selectedIndex == 0,
          ),
          _item(
            icon: Icons.person_search,
            label: 'Leads',
            index: 1,
            selected: selectedIndex == 1,
          ),
          _item(
            icon: Icons.verified,
            label: 'Booked',
            index: 2,
            selected: selectedIndex == 2,
          ),
          _item(
            icon: Icons.people,
            label: 'Agents',
            index: 3,
            selected: selectedIndex == 3,
          ),
          if (CurrentUser.role == UserRole.owner)
            _item(
              icon: Icons.admin_panel_settings,
              label: 'Owner Panel',
              index: 4,
              selected: selectedIndex == 4,
            ),

          const Spacer(),

          // Bottom small utilities
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  child: Text(
                    CurrentUser.name.isNotEmpty
                        ? CurrentUser.name[0].toUpperCase()
                        : 'U',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    CurrentUser.name,
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                ),
                if (onLogout != null)
                  IconButton(
                    tooltip: 'Logout',
                    onPressed: onLogout,
                    icon: const Icon(Icons.logout),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
