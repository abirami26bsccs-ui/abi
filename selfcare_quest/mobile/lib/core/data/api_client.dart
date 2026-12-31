import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'api_exception.dart';
import 'session_store.dart';

class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.sessionStore,
    this.timeout = const Duration(seconds: 15),
    HttpClient Function()? httpClientFactory,
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new;

  final String baseUrl;
  final SessionStore sessionStore;
  final Duration timeout;
  final HttpClient Function() _httpClientFactory;

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParameters,
    bool authenticated = true,
  }) {
    return _requestJson(
      'GET',
      path,
      queryParameters: queryParameters,
      authenticated: authenticated,
    );
  }

  Future<dynamic> post(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return _requestJson(
      'POST',
      path,
      body: body,
      authenticated: authenticated,
    );
  }

  Future<dynamic> patch(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return _requestJson(
      'PATCH',
      path,
      body: body,
      authenticated: authenticated,
    );
  }

  Future<void> delete(
    String path, {
    bool authenticated = true,
  }) async {
    await _requestJson('DELETE', path, authenticated: authenticated);
  }

  Future<Uint8List> getBytes(
    String pathOrAbsolute, {
    bool authenticated = true,
  }) async {
    final uri = _resolveUri(pathOrAbsolute, null);
    final client = _httpClientFactory();
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      if (authenticated) {
        final token = await sessionStore.readToken();
        if (token != null) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        }
      }
      final response = await request.close().timeout(timeout);
      final bytes = await _readResponseBytes(response);
      if (response.statusCode >= 400) {
        throw _parseError(response.statusCode, utf8.decode(bytes, allowMalformed: true));
      }
      return bytes;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 408,
        code: 'TIMEOUT',
        message: 'The server took too long to respond.',
      );
    } on SocketException catch (error) {
      throw ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: 'Could not reach the SelfCareQuest server: ${error.message}',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> _requestJson(
    String method,
    String path, {
    Map<String, String>? queryParameters,
    Object? body,
    required bool authenticated,
  }) async {
    final uri = _resolveUri(path, queryParameters);
    final client = _httpClientFactory();
    try {
      final request = await client.openUrl(method, uri).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (authenticated) {
        final token = await sessionStore.readToken();
        if (token != null) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        }
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }

      final response = await request.close().timeout(timeout);
      if (response.statusCode == HttpStatus.noContent) {
        return null;
      }

      final rawBody = await utf8.decoder.bind(response).join();
      if (response.statusCode >= 400) {
        throw _parseError(response.statusCode, rawBody);
      }

      if (rawBody.trim().isEmpty) return null;
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
        return decoded['data'];
      }
      return decoded;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 408,
        code: 'TIMEOUT',
        message: 'The server took too long to respond.',
      );
    } on SocketException catch (error) {
      throw ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: 'Could not reach the SelfCareQuest server: ${error.message}',
      );
    } finally {
      client.close(force: true);
    }
  }

  Uri _resolveUri(String path, Map<String, String>? queryParameters) {
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final parsedBase = Uri.parse(normalizedBase);
    final Uri target;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      target = Uri.parse(path);
    } else if (path.startsWith('/api/')) {
      target = Uri(
        scheme: parsedBase.scheme,
        host: parsedBase.host,
        port: parsedBase.hasPort ? parsedBase.port : null,
        path: path,
      );
    } else {
      final suffix = path.startsWith('/') ? path : '/$path';
      target = Uri.parse('$normalizedBase$suffix');
    }

    if (queryParameters == null || queryParameters.isEmpty) return target;
    return target.replace(queryParameters: queryParameters);
  }

  Future<Uint8List> _readResponseBytes(HttpClientResponse response) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  ApiException _parseError(int statusCode, String rawBody) {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic> && decoded['error'] is Map<String, dynamic>) {
        final errorMap = decoded['error'] as Map<String, dynamic>;
        final rawDetails = errorMap['details'];
        final details = rawDetails is List
            ? rawDetails
                .whereType<Map<String, dynamic>>()
                .map((item) => '${item['field']}: ${item['message']}')
                .toList(growable: false)
            : const <String>[];
        return ApiException(
          statusCode: statusCode,
          code: errorMap['code'] as String? ?? 'API_ERROR',
          message: errorMap['message'] as String? ?? 'Request failed.',
          details: details,
        );
      }
    } catch (_) {
      // Fall back to a generic ApiException when response body is not JSON.
    }
    return ApiException(
      statusCode: statusCode,
      code: 'API_ERROR',
      message: 'Request failed with status $statusCode.',
    );
  }
}
