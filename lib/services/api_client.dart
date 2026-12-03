import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.message, {this.statusCode = 0});

  @override
  String toString() => message;
}

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;
  ApiClient._internal();

  http.Client _client = http.Client();
  String? _baseUrlOverride;

  /// Allows swapping the underlying HTTP client in unit/widget tests.
  void setHttpClientForTests(http.Client client) {
    _client = client;
  }

  void resetHttpClient() {
    _client = http.Client();
  }

  String get defaultBaseUrl {
    if (AppConstants.apiBaseUrlEnv.trim().isNotEmpty) {
      return _normalizeBaseUrl(AppConstants.apiBaseUrlEnv);
    }
    if (kIsWeb) {
      return 'http://localhost:4000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:4000';
    }
    return 'http://localhost:4000';
  }

  Future<String> getBaseUrl() async {
    if (_baseUrlOverride != null && _baseUrlOverride!.isNotEmpty) {
      return _baseUrlOverride!;
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(AppConstants.keyApiBaseUrlOverride);
    if (saved != null && saved.trim().isNotEmpty) {
      _baseUrlOverride = _normalizeBaseUrl(saved);
      return _baseUrlOverride!;
    }
    return defaultBaseUrl;
  }

  Future<void> setBaseUrlOverride(String? url) async {
    final prefs = await SharedPreferences.getInstance();
    if (url == null || url.trim().isEmpty) {
      _baseUrlOverride = null;
      await prefs.remove(AppConstants.keyApiBaseUrlOverride);
      return;
    }
    final normalized = _normalizeBaseUrl(url);
    _baseUrlOverride = normalized;
    await prefs.setString(AppConstants.keyApiBaseUrlOverride, normalized);
  }

  String _normalizeBaseUrl(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final base = await getBaseUrl();
    final uri = Uri.parse('$base$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    try {
      final http.Response response;
      final encodedBody = body != null ? jsonEncode(body) : null;

      switch (method.toUpperCase()) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(timeout);
          break;
        case 'POST':
          response = await _client
              .post(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        case 'PUT':
          response = await _client
              .put(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        case 'DELETE':
          response = await _client
              .delete(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        default:
          throw ApiException('Unsupported HTTP method: $method');
      }

      Map<String, dynamic> decoded = {};
      if (response.body.isNotEmpty) {
        final rawJson = jsonDecode(response.body);
        if (rawJson is Map<String, dynamic>) {
          decoded = rawJson;
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }

      final message = (decoded['error'] ?? decoded['message'] ?? '').toString().trim();
      throw ApiException(
        message.isNotEmpty
            ? message
            : 'Request failed (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Connection timed out. Check that the Maxxi backend server is running.',
      );
    } catch (e) {
      throw ApiException(
        'Unable to reach Maxxi server ($base). Verify network or server URL.',
      );
    }
  }
}
