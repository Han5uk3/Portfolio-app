import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import 'enquiries_logic.dart';
import 'enquiries_models.dart';

class EnquiriesSnapshot {
  const EnquiriesSnapshot(this.list, this.fetchedAt);
  final EnquiryList list;
  final DateTime fetchedAt;
}

class EnquiriesException implements Exception {
  const EnquiriesException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class TestPushResult {
  const TestPushResult(this.ok, this.message);
  final bool ok;
  final String message;
}

class EnquiriesRepository {
  EnquiriesRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const pageSize = 50;
  static const _cacheKey = 'enquiries_cache';
  static const _filterKey = 'enquiries_filter';

  Map<String, String> get _headers => {'x-stats-key': Config.statsKey, 'content-type': 'application/json'};

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('${Config.statsUrl}$path').replace(queryParameters: query);

  /* ── Cache and saved filters ─────────────────────────── */

  Future<EnquiriesSnapshot?> cached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return null;
      final wrapper = jsonDecode(raw) as Map<String, dynamic>;
      return EnquiriesSnapshot(
        EnquiryList.fromJson(Map<String, dynamic>.from(wrapper['data'] as Map)),
        DateTime.fromMillisecondsSinceEpoch(wrapper['fetchedAt'] as int),
      );
    } catch (_) {
      return null; // bad/old cache
    }
  }

  Future<void> saveCache(EnquiriesSnapshot snap) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode({'fetchedAt': snap.fetchedAt.millisecondsSinceEpoch, 'data': snap.list.toJson()}),
    );
  }

  Future<EnquiryFilter> savedFilter() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_filterKey);
      return raw == null ? EnquiryFilter.none : EnquiryFilter.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return EnquiryFilter.none;
    }
  }

  Future<void> saveFilter(EnquiryFilter f) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_filterKey, jsonEncode(f.toJson()));
  }

  /* ── Hiring requests ─────────────────────────────────── */

  // newest first, pass [before] for older pages
  Future<EnquiryList> list({DateTime? before}) async {
    final body = await _send('GET', '/enquiries', query: {
      'limit': '$pageSize',
      if (before != null) 'before': '${before.millisecondsSinceEpoch}',
    });
    return EnquiryList.fromJson(body);
  }

  Future<EnquiriesSnapshot> fetchFirstPage() async {
    final snap = EnquiriesSnapshot(await list(), DateTime.now());
    await saveCache(snap);
    return snap;
  }

  Future<Enquiry> get(String id) async => Enquiry.fromJson(await _send('GET', '/enquiries/${Uri.encodeComponent(id)}'));

  Future<void> markRead(String id) => _send('POST', '/enquiries/${Uri.encodeComponent(id)}/read');

  Future<Enquiry> update(String id, {String? status, String? note, bool? starred}) async {
    final body = await _send('PATCH', '/enquiries/${Uri.encodeComponent(id)}', body: {
      if (status != null) 'status': status,
      if (note != null) 'note': note,
      if (starred != null) 'starred': starred,
    });
    return Enquiry.fromJson(body);
  }

  Future<void> delete(String id) => _send('DELETE', '/enquiries/${Uri.encodeComponent(id)}');

  /* ── Phones that get notifications ───────────────────── */

  // false until FIREBASE_SERVICE_ACCOUNT is set on the worker
  Future<bool> registerDevice(String token) async {
    final body = await _send('POST', '/devices', body: {'token': token, 'platform': 'android'});
    return body['pushConfigured'] == true;
  }

  Future<void> unregisterDevice(String token) => _send('DELETE', '/devices', body: {'token': token});

  Future<TestPushResult> sendTest() async {
    try {
      final body = await _send('POST', '/devices/test');
      final sent = body['sent'] is num ? (body['sent'] as num).toInt() : 0;
      if (sent == 0) {
        return const TestPushResult(false, 'No phone is registered to get notifications yet.');
      }
      return TestPushResult(
        true,
        'Sent to ${sent == 1 ? 'your phone' : '$sent phones'}. It should arrive in a few seconds.',
      );
    } on EnquiriesException catch (e) {
      return TestPushResult(false, switch (e.statusCode) {
        503 => 'The server can’t send notifications yet. Add the Firebase key to your Worker first.',
        502 => 'The server tried, but Firebase didn’t accept it. ${e.message}',
        _ => e.message,
      });
    }
  }

  /* ── Plumbing ────────────────────────────────────────── */

  Future<Map<String, dynamic>> _send(String method, String path,
      {Map<String, String>? query, Map<String, dynamic>? body}) async {
    if (!Config.isConfigured) throw const EnquiriesException(Config.notConfiguredMessage);
    final req = http.Request(method, _uri(path, query))..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);

    http.Response res;
    try {
      res = await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 20)));
    } on TimeoutException {
      throw const EnquiriesException('The server took too long to answer. Check your connection and try again.');
    } catch (_) {
      throw const EnquiriesException('Couldn’t reach the server. Check your internet connection and try again.');
    }

    Map<String, dynamic>? json;
    try {
      final decoded = jsonDecode(res.body);
      json = decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      json = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300 && json != null) return json;

    final reason = json?['error'] is String ? json!['error'] as String : null;
    throw EnquiriesException(
      switch (res.statusCode) {
        401 => 'The app key doesn’t match the STATS_KEY secret on your Worker. Check lib/config.dart.',
        404 => path.startsWith('/enquiries/')
            ? 'This request no longer exists. It may have been deleted.'
            : 'The server doesn’t know about hiring requests yet. Check that the Worker is up to date.',
        400 => reason ?? 'The server didn’t accept that change.',
        503 => reason ?? 'The Worker isn’t fully set up yet.',
        _ => reason ?? 'The server had a problem. Try again in a moment.',
      },
      statusCode: res.statusCode,
    );
  }
}
