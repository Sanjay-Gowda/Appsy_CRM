enum LeadStatus {
  newLead,
  detailsShared,
  contacted,
  followUp,
  siteVisit,
  booked,
  closed,
  lost,
}

extension LeadStatusLabel on LeadStatus {
  String get label {
    switch (this) {
      case LeadStatus.newLead:
        return 'New';
      case LeadStatus.detailsShared:
        return 'Details Shared';
      case LeadStatus.contacted:
        return 'Contacted';
      case LeadStatus.followUp:
        return 'Follow Up';
      case LeadStatus.siteVisit:
        return 'Site Visit';
      case LeadStatus.booked:
        return 'Booked';
      case LeadStatus.closed:
        return 'Closed';
      case LeadStatus.lost:
        return 'Lost';
    }
  }
}
