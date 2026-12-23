import '../core/app_config.dart';
import '../models/lead.dart';
import '../repositories/lead_repository.dart';

/// The one place leads are loaded and saved.
class LeadStore {
  static bool get remote =>
      AppConfig.hasSupabaseConfig || AppConfig.baseUrl.trim().isNotEmpty;

  static Future<List<Lead>> load() async {
    if (remote) return LeadRepository().fetchLeads();
    throw StateError('Supabase configuration required.');
  }

  static Future<void> save(List<Lead> leads) async {
    if (!remote) throw StateError('Supabase configuration required.');
  }
}
