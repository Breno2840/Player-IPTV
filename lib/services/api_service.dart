import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/channel.dart';

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ApiService {
  static Uri endpoint(String baseUrl) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final base = Uri.tryParse(normalized);
    if (base == null || !base.hasAuthority || !['http', 'https'].contains(base.scheme) || base.host.isEmpty) {
      throw const ApiException('Informe uma URL válida começando com http:// ou https://.');
    }
    return Uri.parse('$normalized/channels');
  }

  static Future<List<Channel>> fetchChannels(String baseUrl) async {
    final uri = endpoint(baseUrl);
    late final http.Response response;
    try {
      response = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const ApiException('Não foi possível conectar. Verifique o endereço e sua conexão.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('O servidor respondeu com erro HTTP ${response.statusCode}.');
    }
    dynamic json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const ApiException('A resposta do servidor não contém um JSON válido.');
    }
    if (json is! Map || json['success'] != true || json['data'] is! List) {
      throw const ApiException('Formato inesperado: a API precisa retornar success=true e data como lista.');
    }
    try {
      return (json['data'] as List).whereType<Map>()
        .map((item) => Channel.fromJson(Map<String, dynamic>.from(item))).toList();
    } catch (_) {
      throw const ApiException('Não foi possível interpretar os canais retornados pela API.');
    }
  }

  static Future<int> testConnection(String baseUrl) async => (await fetchChannels(baseUrl)).length;
}
