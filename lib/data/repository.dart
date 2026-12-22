import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import 'models.dart';

const ranges = <String, String>{
  '24h': '24 hours',
  '7d': '7 days',
  '30d': '30 days',
  '90d': '3 months',
  '365d': '1 year',
};

class Snapshot {
  const Snapshot(this.stats, this.fetchedAt);
  final Stats stats;
  final DateTime fetchedAt;
}

class StatsException implements Exception {
  const StatsException(this.message);
  final String message;
  @override
  String toString() => message;
}

// Caches the last response per range so it opens instantly and works offline.
class StatsRepository {
  static const _rangeKey = 'last_range';
  String _cacheKey(String range) => 'stats_$range';

  Future<String> lastRange() async {
    final prefs = await SharedPreferences.getInstance();
    final r = prefs.getString(_rangeKey);
    return ranges.containsKey(r) ? r! : '7d';
  }

  Future<void> saveRange(String range) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_rangeKey, range);
  }

  Future<Snapshot?> cached(String range) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey(range));
      if (raw == null) return null;
      final wrapper = jsonDecode(raw) as Map<String, dynamic>;
      return Snapshot(
        Stats.fromJson(Map<String, dynamic>.from(wrapper['data'] as Map)),
        DateTime.fromMillisecondsSinceEpoch(wrapper['fetchedAt'] as int),
      );
    } catch (_) {
      return null; // bad/old cache
    }
  }

  Future<Snapshot> fetch(String range) async {
    if (!Config.isConfigured) throw const StatsException(Config.notConfiguredMessage);
    final uri = Uri.parse('${Config.statsUrl}/stats?range=$range');
    http.Response res;
    try {
      res = await http.get(uri, headers: {'x-stats-key': Config.statsKey}).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const StatsException('The stats server took too long to answer. Check your connection and refresh.');
    } catch (_) {
      throw const StatsException('Couldn’t reach the stats server. Check your internet connection and refresh.');
    }

    Map<String, dynamic>? body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      body = null;
    }
    if (res.statusCode != 200 || body == null) {
      final reason = body?['error'] as String?;
      throw StatsException(switch (res.statusCode) {
        401 => 'The app key doesn’t match the STATS_KEY secret on your Worker. Check lib/config.dart.',
        503 => reason ?? 'The Worker isn’t set up yet: add the STATS_KEY secret in Cloudflare.',
        404 => 'Stats address not found. Check statsUrl in lib/config.dart.',
        _ => reason ?? 'The stats server returned an error (${res.statusCode}).',
      });
    }

    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey(range), jsonEncode({'fetchedAt': now.millisecondsSinceEpoch, 'data': body}));
    return Snapshot(Stats.fromJson(body), now);
  }
}
