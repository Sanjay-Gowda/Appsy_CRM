import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
import '../models/lead.dart';
import '../repositories/lead_repository.dart';

/// The one place leads are loaded and saved.
class LeadStore {
  static const _key = 'appsy_leads_v1';
  static bool get remote =>
      AppConfig.hasSupabaseConfig || AppConfig.baseUrl.trim().isNotEmpty;

  static Future<List<Lead>> load() async {
    if (remote) return LeadRepository().fetchLeads();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Lead.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      // Keep a copy so a later save cannot destroy unreadable data.
      await prefs.setString('${_key}_backup', raw);
      return [];
    }
  }

  static Future<void> save(List<Lead> leads) async {
    if (remote) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(leads.map((l) => l.toJson()).toList()));
  }
}
