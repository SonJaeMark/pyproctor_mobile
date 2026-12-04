import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/config.dart';
import '../models/attempt.dart';
import '../models/exam.dart';
import '../models/question.dart';
import '../models/user_profile.dart';
import 'api_exception.dart';
import 'token_storage.dart';

/// Talks ONLY to the PyProctor API gateway.
class ApiClient {
  ApiClient({http.Client? httpClient, TokenStorage? storage})
      : _http = httpClient ?? http.Client(),
        _storage = storage ?? TokenStorage();

  final http.Client _http;
  final TokenStorage _storage;

  static final _safeId = RegExp(r'^[\w-]+$');

  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshing;

  Uri _uri(String path) => Uri.parse('${AppConfig.gatewayUrl}$path');

  // ------------------------------------------------------------- auth

  Future<UserProfile> login(String email, String password) async {
    final data = await _call(
      'POST',
      '/api/v1/auth/login',
      auth: false,
      body: {'email': email, 'password': password},
    );
    if (data is! Map || data['accessToken'] is! String) {
      throw const ApiException('Unexpected response from the server.', 502);
    }
    _accessToken = data['accessToken'] as String;
    final refresh = data['refreshToken'];
    if (refresh is String && refresh.isNotEmpty) {
      _refreshToken = refresh;
      await _storage.saveRefresh(refresh);
    }
    return me();
  }

  /// Silent sign-in with the refresh token saved in the keystore.
  Future<UserProfile?> resume() async {
    _refreshToken ??= await _storage.readRefresh();
    if (_refreshToken == null) return null;
    if (!await _refresh()) return null;
    return me();
  }

  Future<UserProfile> me() async {
    final data = await _call('GET', '/api/v1/auth/me');
    if (data is! Map) {
      throw const ApiException('Unexpected response from the server.', 502);
    }
    return UserProfile.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> logout() async {
    final access = _accessToken;
    final refresh = _refreshToken ?? await _storage.readRefresh();
    await _clearSession(); // always clear local state first
    if (access == null) return;
    try {
      await _http
          .post(
            _uri('/api/v1/auth/logout'),
            headers: {
              'Authorization': 'Bearer $access',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'refreshToken': refresh ?? ''}),
          )
          .timeout(AppConfig.requestTimeout);
    } catch (_) {
      // best effort
    }
  }

  // ------------------------------------------------------------ exams

  /// GET /api/v1/exam — the Exam Service already filters this list
  /// to the exams assigned to the signed-in student.
  Future<List<Exam>> listExams() async {
    final data = await _call('GET', '/api/v1/exam');
    if (data is! List) {
      throw const ApiException('Unexpected response from the server.', 502);
    }
    final exams = <Exam>[];
    for (final item in data) {
      if (item is Map) {
        final exam = Exam.tryParse(Map<String, dynamic>.from(item));
        if (exam != null) exams.add(exam);
      }
    }
    // Open first, then upcoming, unknown, closed; earliest start first.
    const rank = {
      ExamAvailability.open: 0,
      ExamAvailability.upcoming: 1,
      ExamAvailability.unknown: 2,
      ExamAvailability.closed: 3,
    };
    exams.sort((a, b) {
      final r = rank[a.availability]!.compareTo(rank[b.availability]!);
      if (r != 0) return r;
      if (a.start == null && b.start == null) return 0;
      if (a.start == null) return 1;
      if (b.start == null) return -1;
      return a.start!.compareTo(b.start!);
    });
    return exams;
  }

  // ----------------------------------------------------- exam session

  /// POST /api/v1/exam/{examId}/sessions/start
  /// 201 = new attempt, 200 = resumed an existing attempt.
  Future<Attempt> startSession(String examId) async {
    final data = await _call(
      'POST',
      '/api/v1/exam/${_safe(examId)}/sessions/start',
      body: <String, dynamic>{},
    );
    if (data is! Map) {
      throw const ApiException('Unexpected response from the server.', 502);
    }
    return Attempt.fromJson(Map<String, dynamic>.from(data));
  }

  /// GET /api/v1/exam/{examId}/questions (works only after the session started).
  Future<ExamPaper> getQuestions(String examId) async {
    final data = await _call('GET', '/api/v1/exam/${_safe(examId)}/questions');
    if (data is! Map) {
      throw const ApiException('Unexpected response from the server.', 502);
    }
    return ExamPaper.fromJson(Map<String, dynamic>.from(data));
  }

  /// POST /api/v1/exams/sessions/{attemptId}/submit
  Future<void> submitSession(
    String attemptId, {
    required List<Map<String, dynamic>> answers,
    required int timeRemaining,
  }) async {
    await _call(
      'POST',
      '/api/v1/exams/sessions/${_safe(attemptId)}/submit',
      body: {'answers': answers, 'timeRemaining': timeRemaining},
    );
  }

  String _safe(String id) {
    if (!_safeId.hasMatch(id)) {
      throw const ApiException('Invalid identifier.', 400);
    }
    return id;
  }

  // -------------------------------------------------------- internals

  Future<dynamic> _call(
    String method,
    String path, {
    bool auth = true,
    Object? body,
  }) async {
    var resp = await _send(method, path, auth: auth, body: body);
    if (resp.statusCode == 401 && auth && await _refresh()) {
      resp = await _send(method, path, auth: auth, body: body);
    }
    return _parse(resp, auth);
  }

  Future<http.Response> _send(
    String method,
    String path, {
    bool auth = true,
    Object? body,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (auth) {
      final token = _accessToken;
      if (token == null) {
        throw const SessionExpiredException('You are not signed in.');
      }
      headers['Authorization'] = 'Bearer $token';
    }

    final uri = _uri(path);
    final encoded = body == null ? null : jsonEncode(body);

    try {
      final future = switch (method) {
        'GET' => _http.get(uri, headers: headers),
        'POST' => _http.post(uri, headers: headers, body: encoded),
        _ => throw ArgumentError('Unsupported method $method'),
      };
      return await future.timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw const ApiException(
        'The server took too long to respond. It may be waking up — please try again.',
        504,
      );
    } on IOException catch (e) {
      if (kDebugMode) debugPrint('Network IOException: $e');
      throw const ApiException(
        'Cannot reach the server. Check your internet connection.',
        502,
      );
    } on http.ClientException catch (e) {
      if (kDebugMode) debugPrint('Network ClientException: $e');
      throw const ApiException(
        'Cannot reach the server. Check your internet connection.',
        502,
      );
    }
  }

  /// One refresh at a time, even if several requests hit 401 together.
  Future<bool> _refresh() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    final refresh = _refreshToken;
    if (refresh == null) return false;

    final resp = await _send(
      'POST',
      '/api/v1/auth/refresh',
      auth: false,
      body: {'refreshToken': refresh},
    );
    if (resp.statusCode != 200) {
      await _clearSession();
      return false;
    }
    try {
      final data = _decodeBody(resp);
      _accessToken = (data as Map)['accessToken'] as String;
      return true;
    } catch (_) {
      await _clearSession();
      return false;
    }
  }

  Future<void> _clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    await _storage.clear();
  }

  dynamic _decodeBody(http.Response resp) {
    List<int> bytes = resp.bodyBytes;
    if (bytes.isEmpty) return null;
    // Guard against a double-gzipped body coming back through the gateway.
    if (bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
      bytes = gzip.decode(bytes);
    }
    return jsonDecode(utf8.decode(bytes));
  }

  dynamic _parse(http.Response resp, bool auth) {
    if (resp.statusCode == 204) return null;

    dynamic body;
    try {
      body = _decodeBody(resp);
    } catch (_) {
      body = null;
    }

    if (resp.statusCode >= 200 && resp.statusCode < 300) return body;

    final message =
        body is Map ? (body['error'] ?? body['message'])?.toString() : null;

    if (resp.statusCode == 401 && auth) throw const SessionExpiredException();
    if (resp.statusCode == 429) {
      throw ApiException(
        message ?? 'Too many attempts. Please wait a moment and try again.',
        429,
      );
    }
    throw ApiException(
      message ?? 'Request failed (HTTP ${resp.statusCode}).',
      resp.statusCode,
    );
  }
}