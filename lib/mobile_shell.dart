import 'package:appsy_crm/models/constants.dart';
import 'package:material_ui/material_ui.dart';
import 'core/permissions.dart';
import 'pages/leads_page.dart';
import 'pages/booked_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/agents_page.dart';
import 'pages/owner_panel_page.dart';
import 'services/auth_service.dart';

class MobileShell extends StatefulWidget {
  const MobileShell({super.key});

  @override
  State<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<MobileShell> {
  int selectedIndex = 1; // default to Leads
  final AuthService _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    final isOwner = Permissions.canOpenOwnerPanel(CurrentUser.role);
    final items = <BottomNavigationBarItem>[
      const BottomNavigationBarItem(
        icon: Icon(Icons.dashboard),
        label: 'Dashboard',
      ),
      const BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Leads'),
      const BottomNavigationBarItem(icon: Icon(Icons.verified), label: 'Booked'),
      const BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Agents'),
      if (isOwner)
        const BottomNavigationBarItem(
          icon: Icon(Icons.admin_panel_settings),
          label: 'Owner',
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_getTitle()),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: () => _authService.logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _getPage(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          setState(() => selectedIndex = index);
        },
        items: items,
      ),
    );
  }

  String _getTitle() {
    switch (selectedIndex) {
      case 1:
        return 'Leads';
      case 2:
        return 'Booked';
      case 3:
        return 'Agents';
      case 4:
        return 'Owner Panel';
      default:
        return 'Dashboard';
    }
  }

  Widget _getPage() {
    switch (selectedIndex) {
      case 1:
        return LeadsPage(role: CurrentUser.role);
      case 2:
        return const BookedPage();
      case 3:
        return const AgentsPage();
      case 4:
        return Permissions.canOpenOwnerPanel(CurrentUser.role)
            ? const OwnerPanelPage()
            : const DashboardPage();
      default:
        return const DashboardPage();
    }
  }
}
