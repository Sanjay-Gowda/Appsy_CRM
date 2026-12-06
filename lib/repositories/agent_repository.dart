import '../models/agent.dart';
import '../services/api_client.dart';

class AgentRepository {
  final ApiClient _api = ApiClient();

  Future<List<Agent>> fetchAgents() async {
    final list = await _api.getList('/agents');
    return list
        .map((e) => Agent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}

