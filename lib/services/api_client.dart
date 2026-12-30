import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client, FlutterSecureStorage? storage})
    : _client = client ?? http.Client(),
      _storage = storage ?? const FlutterSecureStorage();

  static const _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const tomtomApiKey = String.fromEnvironment('TOMTOM_API_KEY');
  final http.Client _client;
  final FlutterSecureStorage _storage;
  String? _token;

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (!kDebugMode) return '';
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  bool get isConfigured => baseUrl.isNotEmpty;
  bool get hasTomTomKey => tomtomApiKey.isNotEmpty;

  Future<void> restoreToken() async {
    _token = await _storage.read(key: 'buildpro_access_token');
  }

  Future<void> saveToken(String token) async {
    await _storage.write(key: 'buildpro_access_token', value: token);
    _token = token;
  }

  Future<void> clearToken() async {
    await _storage.delete(key: 'buildpro_access_token');
    _token = null;
  }

  Future<Map<String, dynamic>> get(String path) => _request('GET', path);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic> body = const {},
    bool authenticated = true,
  }) => _request('POST', path, body: body, authenticated: authenticated);

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic> body = const {},
    bool authenticated = true,
  }) => _request('PUT', path, body: body, authenticated: authenticated);

  Future<Map<String, dynamic>> delete(
    String path, {
    bool authenticated = true,
  }) => _request('DELETE', path, authenticated: authenticated);

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    if (baseUrl.isEmpty) {
      throw const ApiException(
        'API is not configured. Set API_BASE_URL when launching BuildPro.',
      );
    }
    final uri = Uri.parse(baseUrl).resolve(path);
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (authenticated && _token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }
    try {
      late final http.Response response;
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers);
        case 'POST':
          response = await _client.post(
            uri,
            headers: headers,
            body: jsonEncode(body),
          );
        case 'PUT':
          response = await _client.put(
            uri,
            headers: headers,
            body: jsonEncode(body),
          );
        case 'DELETE':
          response = await _client.delete(uri, headers: headers);
        default:
          throw ApiException('Unsupported HTTP method: $method');
      }
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const ApiException('The server returned an invalid response.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          decoded['message'] as String? ??
              'Request failed (${response.statusCode}).',
        );
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on FormatException {
      throw const ApiException('The server returned malformed JSON.');
    } on http.ClientException {
      throw ApiException(
        'Could not reach the server at $baseUrl. Start the BuildPro backend (cd backend && npm start) and try again.',
      );
    }
  }
}
