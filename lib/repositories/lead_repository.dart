import '../models/lead.dart';
import '../services/api_client.dart';

class LeadRepository {
  final ApiClient _api = ApiClient();

  Future<List<Lead>> fetchLeads() async {
    final list = await _api.getList('/leads');
    return list
        .map((e) => Lead.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Lead> createLead(Lead lead) async {
    final res = await _api.postJson('/leads', lead.toJson());
    return Lead.fromJson(res);
  }

  Future<Lead> updateLead(Lead lead) async {
    final res = await _api.patchJson('/leads/${lead.id}', lead.toJson());
    return Lead.fromJson(res);
  }

  Future<void> deleteLead(String leadId) async {
    await _api.delete('/leads/$leadId');
  }
}
