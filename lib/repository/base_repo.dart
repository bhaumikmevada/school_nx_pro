import 'dart:convert';
import 'dart:developer';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:school_nx_pro/utils/api_urls.dart';
import 'package:school_nx_pro/utils/my_sharepreferences.dart';
import 'package:school_nx_pro/utils/http_client_manager.dart';

class BaseRepository {
  /// Ek time par sirf ek refresh chalega (sab instances ke liye shared)
  static Future<bool>? _refreshing;

  http.Client _createSafeClient() {
    return HttpClientManager.instance.getClient();
  }

  /// ========== Common request sender ==========
  Future<http.Response> _send({
    required String method,
    required String api,
    Object? body,
    bool token = false,
    bool isRetry = false,
  }) async {
    final url = ApiUrls.baseUrl + api;
    final client = _createSafeClient();

    String? accessToken;
    if (token) {
      accessToken = await MySharedPreferences.instance.getStringValue("token");
    }

    debugPrint("Authorization Token : ${accessToken}");

    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (accessToken != null && accessToken.isNotEmpty)
        'Authorization': 'Bearer $accessToken',
    };

    log(url, name: method);
    if (body != null) log(body.toString(), name: '$api data');

    final uri = Uri.parse(url);
    late http.Response response;

    switch (method) {
      case 'POST':
        response = await client.post(uri,
            headers: headers, body: body != null ? json.encode(body) : null);
        break;
      case 'PUT':
        response = await client.put(uri,
            headers: headers, body: body != null ? json.encode(body) : null);
        break;
      case 'DELETE':
        response = await client.delete(uri, headers: headers);
        break;
      case 'GET_BODY':
        final request = http.Request('GET', uri)
          ..headers.addAll(headers)
          ..body = body != null ? json.encode(body) : '';
        response = await http.Response.fromStream(await client.send(request));
        break;
      default: // GET
        response = await client.get(uri, headers: headers);
    }

    log(response.statusCode.toString(), name: 'Response Code ($method $api)');

    // 403 par sirf EK baar refresh + retry
    if (response.statusCode == 403 && token && !isRetry) {
      debugPrint("403 received -> trying refresh token (once)");
      final refreshed = await refreshToken();
      if (refreshed) {
        return _send(
          method: method,
          api: api,
          body: body,
          token: token,
          isRetry: true, // <-- ye loop rokta hai
        );
      }
      debugPrint("Refresh failed, not retrying");
    }

    if (response.statusCode == 403) {
      log(response.body, name: '403 body (retry nahi hoga)');
    }

    return response;
  }

  /// ========== POST ==========
  Future<http.Response> postHttp({
    required Map<String, dynamic> data,
    required String api,
    bool token = false,
  }) =>
      _send(method: 'POST', api: api, body: data, token: token);

  /// ========== GET ==========
  Future<http.Response> getHttp({
    required String api,
    bool token = false,
  }) =>
      _send(method: 'GET', api: api, token: token);

  /// ========== PUT ==========
  Future<http.Response> putHttp({
    required Map<String, dynamic> data,
    required String api,
    bool token = false,
  }) =>
      _send(method: 'PUT', api: api, body: data, token: token);

  /// ========== DELETE ==========
  Future<http.Response> deleteHttp({
    required String api,
    bool token = false,
  }) =>
      _send(method: 'DELETE', api: api, token: token);

  /// ========== GET with body ==========
  Future<http.Response> getRequest({
    required Map<String, dynamic> data,
    required String api,
    bool token = false,
  }) =>
      _send(method: 'GET_BODY', api: api, body: data, token: token);

  /// ========== POST with List body ==========
  Future<http.Response> newPostHttp({
    required List<Map<String, dynamic>> data,
    required String api,
    bool token = false,
  }) =>
      _send(method: 'POST', api: api, body: data, token: token);

  /// ========== Refresh Token (shared, single in-flight) ==========
  Future<bool> refreshToken() {
    // Agar refresh pehle se chal raha hai to usi ka result use karo
    if (_refreshing != null) return _refreshing!;

    _refreshing = _doRefreshToken().whenComplete(() {
      _refreshing = null;
    });
    return _refreshing!;
  }

  Future<bool> _doRefreshToken() async {
    try {
      final oldToken =
      await MySharedPreferences.instance.getStringValue("token");
      final url = ApiUrls.baseUrl + ApiUrls.refreshToken;
      final client = _createSafeClient();

      log(url, name: 'refreshToken URL');

      final response = await client.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $oldToken',
        },
      );

      log(response.body, name: 'response refreshToken');

      if (response.statusCode != 200 && response.statusCode != 201) {
        return false;
      }

      final newToken = json.decode(response.body)['data'];
      if (newToken == null || newToken.toString().isEmpty) return false;

      await MySharedPreferences.instance
          .setStringValue("token", newToken.toString());
      return true;
    } catch (e) {
      log("Failed to refresh token: $e");
      return false;
    }
  }
}