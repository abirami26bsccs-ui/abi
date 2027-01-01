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
    this.onSessionExpired,
    HttpClient Function()? httpClientFactory,
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new;

  final String baseUrl;
  final SessionStore sessionStore;
  final Duration timeout;
  final void Function()? onSessionExpired;
  final HttpClient Function() _httpClientFactory;

  Future<bool>? _refreshInFlight;

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParameters,
    bool authenticated = true,
  }) {
    return _requestWithRefresh(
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
    return _requestWithRefresh(
      'POST',
      path,
      body: body,
      authenticated: authenticated,
    );
  }

  Future<dynamic> postMultipart(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required String fileName,
    required String contentType,
    required Uint8List bytes,
    bool authenticated = true,
  }) async {
    try {
      return await _requestMultipart(
        path,
        fields: fields,
        fileField: fileField,
        fileName: fileName,
        contentType: contentType,
        bytes: bytes,
        authenticated: authenticated,
      );
    } on ApiException catch (error) {
      if (!authenticated || !error.isUnauthorized) rethrow;
      final refreshed = await refreshAccessToken();
      if (!refreshed) rethrow;
      return _requestMultipart(
        path,
        fields: fields,
        fileField: fileField,
        fileName: fileName,
        contentType: contentType,
        bytes: bytes,
        authenticated: true,
      );
    }
  }

  Future<dynamic> patch(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return _requestWithRefresh(
      'PATCH',
      path,
      body: body,
      authenticated: authenticated,
    );
  }

  Future<dynamic> put(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return _requestWithRefresh(
      'PUT',
      path,
      body: body,
      authenticated: authenticated,
    );
  }

  Future<void> delete(
    String path, {
    bool authenticated = true,
  }) async {
    await _requestWithRefresh('DELETE', path, authenticated: authenticated);
  }

  Future<Uint8List> getBytes(
    String pathOrAbsolute, {
    bool authenticated = true,
    bool allowRefresh = true,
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
      if (response.statusCode == HttpStatus.unauthorized &&
          authenticated &&
          allowRefresh) {
        final refreshed = await refreshAccessToken();
        if (refreshed) {
          return getBytes(
            pathOrAbsolute,
            authenticated: true,
            allowRefresh: false,
          );
        }
      }
      if (response.statusCode >= 400) {
        throw _parseError(
          response.statusCode,
          utf8.decode(bytes, allowMalformed: true),
        );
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

  /// Single-flight token refresh so concurrent 401 responses rotate once.
  Future<bool> refreshAccessToken() {
    final existing = _refreshInFlight;
    if (existing != null) return existing;

    final future = _performRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
    _refreshInFlight = future;
    return future;
  }

  Future<bool> _performRefresh() async {
    final refreshToken = await sessionStore.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await sessionStore.clearTokens();
      onSessionExpired?.call();
      return false;
    }

    try {
      final data = await _requestJson(
        'POST',
        '/auth/refresh',
        body: {'refreshToken': refreshToken},
        authenticated: false,
      ) as Map<String, dynamic>;
      final nextAccess = data['token'] as String?;
      final nextRefresh = data['refreshToken'] as String?;
      if (nextAccess == null || nextRefresh == null) {
        await sessionStore.clearTokens();
        onSessionExpired?.call();
        return false;
      }
      await sessionStore.saveTokens(
        accessToken: nextAccess,
        refreshToken: nextRefresh,
      );
      return true;
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await sessionStore.clearTokens();
        onSessionExpired?.call();
      }
      return false;
    }
  }

  Future<dynamic> _requestWithRefresh(
    String method,
    String path, {
    Map<String, String>? queryParameters,
    Object? body,
    required bool authenticated,
  }) async {
    try {
      return await _requestJson(
        method,
        path,
        queryParameters: queryParameters,
        body: body,
        authenticated: authenticated,
      );
    } on ApiException catch (error) {
      if (!authenticated || !error.isUnauthorized || path == '/auth/refresh') {
        rethrow;
      }
      final refreshed = await refreshAccessToken();
      if (!refreshed) rethrow;
      return _requestJson(
        method,
        path,
        queryParameters: queryParameters,
        body: body,
        authenticated: true,
      );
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
      return _decodeJsonResponse(
        response.statusCode,
        await _readResponseBytes(response),
      );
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

  Future<dynamic> _requestMultipart(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required String fileName,
    required String contentType,
    required Uint8List bytes,
    required bool authenticated,
  }) async {
    final boundary = 'selfcarequest-${DateTime.now().microsecondsSinceEpoch}';
    final payload = BytesBuilder(copy: false);
    String safeHeader(String value) =>
        value.replaceAll(RegExp(r'[\r\n"]'), '');

    for (final entry in fields.entries) {
      payload.add(
        utf8.encode(
          '--$boundary\r\n'
          'Content-Disposition: form-data; name="${safeHeader(entry.key)}"\r\n'
          '\r\n'
          '${entry.value}\r\n',
        ),
      );
    }
    payload.add(
      utf8.encode(
        '--$boundary\r\n'
        'Content-Disposition: form-data; name="${safeHeader(fileField)}"; '
        'filename="${safeHeader(fileName)}"\r\n'
        'Content-Type: ${safeHeader(contentType)}\r\n'
        '\r\n',
      ),
    );
    payload.add(bytes);
    payload.add(utf8.encode('\r\n--$boundary--\r\n'));

    final client = _httpClientFactory();
    try {
      final request = await client
          .postUrl(_resolveUri(path, null))
          .timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );
      if (authenticated) {
        final token = await sessionStore.readToken();
        if (token != null) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        }
      }
      final body = payload.takeBytes();
      request.contentLength = body.length;
      request.add(body);
      final response = await request.close().timeout(timeout);
      return _decodeJsonResponse(
        response.statusCode,
        await _readResponseBytes(response),
      );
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

  dynamic _decodeJsonResponse(int statusCode, Uint8List bytes) {
    if (statusCode == HttpStatus.noContent) return null;
    final rawBody = utf8.decode(bytes, allowMalformed: true);
    if (statusCode >= 400) throw _parseError(statusCode, rawBody);
    if (rawBody.trim().isEmpty) return null;
    final decoded = jsonDecode(rawBody);
    if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
      return decoded['data'];
    }
    return decoded;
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
      if (decoded is Map<String, dynamic> &&
          decoded['error'] is Map<String, dynamic>) {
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
