import 'package:appsy_crm/models/constants.dart';
import 'package:material_ui/material_ui.dart';
import 'core/permissions.dart';
import 'pages/leads_page.dart';
import 'pages/booked_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/agents_page.dart';
import 'pages/owner_panel_page.dart';
import 'services/auth_service.dart';
import 'widgets/sidebar.dart';

class DesktopShell extends StatefulWidget {
  const DesktopShell({super.key});

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  int selectedIndex = 0;
  final AuthService _authService = AuthService();

  Future<void> _logout() async {
    await _authService.logout();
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

  String _getTitle() {
    switch (selectedIndex) {
      case 1:
        return 'Leads';
      case 2:
        return 'Booked';
      case 3:
        return 'Agents';
      case 4:
        return Permissions.canOpenOwnerPanel(CurrentUser.role)
            ? 'Owner Panel'
            : 'Dashboard';
      default:
        return 'Dashboard';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Sidebar(
          selectedIndex: selectedIndex,
          onItemSelected: (i) => setState(() => selectedIndex = i),
          onLogout: _logout,
        ),

        Expanded(
          child: Column(
            children: [
              // Top bar (keeps minimal styling)
              Container(
                height: 64,
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                alignment: Alignment.centerLeft,
                child: Text(
                  _getTitle(),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              // Page content
              Expanded(child: _getPage()),
            ],
          ),
        ),
      ],
    );
  }
}
