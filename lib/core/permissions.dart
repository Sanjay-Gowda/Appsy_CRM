import '../models/constants.dart';

class Permissions {
  static bool canManageAgents(UserRole role) {
    return role == UserRole.owner || role == UserRole.manager;
  }

  static bool canDeleteLeads(UserRole role) {
    return role == UserRole.owner || role == UserRole.manager;
  }

  static bool canOpenOwnerPanel(UserRole role) {
    return role == UserRole.owner;
  }
}

