import '../models/project.dart';
import '../services/api_client.dart';

class ProjectRepository {
  final ApiClient _api = ApiClient();

  Future<List<Project>> fetchProjects() async {
    final list = await _api.getList('/projects');
    return list
        .map((e) => Project.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}

