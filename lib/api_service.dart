import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiService {
  String baseUrl;
  String? token;

  ApiService({required this.baseUrl, this.token});

  String normalizeUrl(String raw) => raw.trim().replaceAll(RegExp(r'/+$'), '');

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final base = normalizeUrl(baseUrl);
    final full = '$base${path.startsWith('/') ? '' : '/'}$path';
    final uri = Uri.parse(full);
    if (query == null || query.isEmpty) return uri;
    final params = <String, String>{};
    query.forEach((k, v) {
      if (v != null) params[k] = v.toString();
    });
    return uri.replace(queryParameters: {...uri.queryParameters, ...params});
  }

  Map<String, String> _headers({bool json = true}) => {
        if (json) 'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> get(String path,
      {Map<String, dynamic>? query, Duration? timeout}) async {
    final response = await http
        .get(_uri(path, query), headers: _headers())
        .timeout(timeout ?? const Duration(seconds: 10));
    return _decode(response);
  }

  Future<Map<String, dynamic>> post(String path,
      {Map<String, dynamic>? body, Duration? timeout}) async {
    final response = await http
        .post(_uri(path), headers: _headers(), body: jsonEncode(body ?? {}))
        .timeout(timeout ?? const Duration(seconds: 10));
    return _decode(response);
  }

  Future<Map<String, dynamic>> put(String path,
      {Map<String, dynamic>? body, Duration? timeout}) async {
    final response = await http
        .put(_uri(path), headers: _headers(), body: jsonEncode(body ?? {}))
        .timeout(timeout ?? const Duration(seconds: 10));
    return _decode(response);
  }

  Future<Map<String, dynamic>> patch(String path,
      {Map<String, dynamic>? body, Duration? timeout}) async {
    final response = await http
        .patch(_uri(path), headers: _headers(), body: jsonEncode(body ?? {}))
        .timeout(timeout ?? const Duration(seconds: 10));
    return _decode(response);
  }

  Future<Map<String, dynamic>> delete(String path, {Duration? timeout}) async {
    final response = await http
        .delete(_uri(path), headers: _headers())
        .timeout(timeout ?? const Duration(seconds: 10));
    return _decode(response);
  }

  Future<Map<String, dynamic>> multipart(
    String path, {
    Map<String, String> fields = const {},
    Map<String, String> files = const {},
    Duration? timeout,
  }) async {
    final request = http.MultipartRequest('POST', _uri(path));
    request.headers.addAll(_headers(json: false));
    request.fields.addAll(fields);
    for (final entry in files.entries) {
      if (entry.value.isEmpty) continue;
      final file = File(entry.value);
      if (!await file.exists()) {
        throw ApiException('الملف المحدد غير موجود: ${entry.value}');
      }
      request.files.add(await http.MultipartFile.fromPath(entry.key, entry.value));
    }
    final streamed = await request.send().timeout(timeout ?? const Duration(seconds: 120));
    final response = await http.Response.fromStream(streamed);
    return _decode(response);
  }

  Map<String, dynamic> _decode(http.Response response) {
    String bodyText = '';
    try {
      bodyText = utf8.decode(response.bodyBytes);
    } catch (_) {
      bodyText = response.body;
    }
    Map<String, dynamic> data = {};
    if (bodyText.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(bodyText);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        } else if (decoded is Map) {
          data = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        data = {};
      }
    }
    if (response.statusCode >= 400) {
      final msg = (data['error'] ?? data['message'] ?? '').toString();
      throw ApiException(
        msg.isNotEmpty ? msg : 'خطأ من الخادم (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
    return data;
  }
}
