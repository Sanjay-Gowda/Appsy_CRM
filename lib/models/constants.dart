enum LeadViewFilter {
  all,
  todayNew,
  pendingFollowUp,
  overdueFollowUp,
  siteVisit,
  booked,
}

enum LeadSortOrder { overdueNewest, newest, oldest }

enum UserRole { owner, manager, executive }

class CurrentUser {
  static String id = 'manager-1';
  static UserRole role = UserRole.executive;
  static String team = 'Team A';
  static String teamId = 'team-a';
  static String name = 'Manager 1';
}

/// Shared UI constants used across the app.
class UIConstants {
  static const int desktopBreakpoint = 1024;
}
