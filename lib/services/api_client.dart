import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/app_config.dart';
import '../core/session_store.dart';

class ApiClient {
  Map<String, String> _headers({bool json = true}) {
    final token = SessionStore.currentUser.value?.token ?? '';
    return {
      if (json) 'Content-Type': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path) => Uri.parse('${AppConfig.baseUrl}$path');

  Future<Map<String, dynamic>> getJson(String path) async {
    final res = await http.get(_uri(path), headers: _headers(json: false));
    _throwIfNotSuccess(res);
    return _decodeObject(res.body);
  }

  Future<List<dynamic>> getList(String path) async {
    final res = await http.get(_uri(path), headers: _headers(json: false));
    _throwIfNotSuccess(res);
    return _decodeList(res.body);
  }

  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    final res = await http.post(
      _uri(path),
      headers: _headers(),
      body: jsonEncode(body),
    );
    _throwIfNotSuccess(res);
    return _decodeObject(res.body);
  }

  Future<Map<String, dynamic>> patchJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    final res = await http.patch(
      _uri(path),
      headers: _headers(),
      body: jsonEncode(body),
    );
    _throwIfNotSuccess(res);
    return _decodeObject(res.body);
  }

  Future<void> delete(String path) async {
    final res = await http.delete(_uri(path), headers: _headers(json: false));
    _throwIfNotSuccess(res);
  }

  static void _throwIfNotSuccess(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    throw Exception('API ${res.statusCode}: ${res.body}');
  }

  static Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return {};
    return jsonDecode(body) as Map<String, dynamic>;
  }

  static List<dynamic> _decodeList(String body) {
    if (body.isEmpty) return <dynamic>[];
    return jsonDecode(body) as List<dynamic>;
  }
}
