// GET /stats response

int _int(dynamic v) => v is num ? v.round() : int.tryParse('$v') ?? 0;
String? _str(dynamic v) => v is String && v.trim().isNotEmpty ? v : null;
DateTime _time(dynamic v) => DateTime.fromMillisecondsSinceEpoch(_int(v));
List<Map<String, dynamic>> _list(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : const [];

class LabelCount {
  const LabelCount(this.label, this.visits);
  final String label;
  final int visits;

  static List<LabelCount> listFrom(dynamic json, [String key = 'label']) => _list(json)
      .map((m) => LabelCount(_str(m[key]) ?? 'Unknown', _int(m['visits'])))
      .toList();
}

class CityCount {
  const CityCount({required this.city, this.region, this.country, required this.visits});
  final String city;
  final String? region;
  final String? country;
  final int visits;

  static List<CityCount> listFrom(dynamic json) => _list(json)
      .map((m) => CityCount(
            city: _str(m['city']) ?? 'Unknown',
            region: _str(m['region']),
            country: _str(m['country']),
            visits: _int(m['visits']),
          ))
      .toList();
}

class ActionCount {
  const ActionCount(this.name, this.count, this.visits);
  final String name;
  final int count;
  final int visits;

  static List<ActionCount> listFrom(dynamic json) =>
      _list(json).map((m) => ActionCount(_str(m['name']) ?? '', _int(m['count']), _int(m['visits']))).toList();
}

class ActionDetail {
  const ActionDetail(this.name, this.detail, this.count);
  final String name;
  final String detail;
  final int count;

  static List<ActionDetail> listFrom(dynamic json) =>
      _list(json).map((m) => ActionDetail(_str(m['name']) ?? '', _str(m['detail']) ?? '', _int(m['count']))).toList();
}

class VisitAction {
  const VisitAction(this.at, this.name, this.detail);
  final DateTime at;
  final String name;
  final String? detail;
}

class Visit {
  const Visit({
    required this.id,
    required this.startedAt,
    required this.lastSeen,
    required this.duration,
    this.path,
    this.referrer,
    this.source,
    this.country,
    this.region,
    this.city,
    this.timezone,
    this.network,
    this.device,
    this.os,
    this.browser,
    this.language,
    this.screen,
    required this.returning,
    this.theme,
    required this.sections,
    required this.maxScroll,
    this.loadMs,
    required this.actions,
  });

  final String id;
  final DateTime startedAt;
  final DateTime lastSeen;
  final Duration duration;
  final String? path, referrer, source, country, region, city, timezone, network;
  final String? device, os, browser, language, screen, theme;
  final bool returning;
  final List<String> sections;
  final int maxScroll;
  final int? loadMs;
  final List<VisitAction> actions;

  factory Visit.fromJson(Map<String, dynamic> m) => Visit(
        id: '${m['id']}',
        startedAt: _time(m['startedAt']),
        lastSeen: _time(m['lastSeen']),
        duration: Duration(milliseconds: _int(m['durationMs'])),
        path: _str(m['path']),
        referrer: _str(m['referrer']),
        source: _str(m['source']),
        country: _str(m['country']),
        region: _str(m['region']),
        city: _str(m['city']),
        timezone: _str(m['timezone']),
        network: _str(m['network']),
        device: _str(m['device']),
        os: _str(m['os']),
        browser: _str(m['browser']),
        language: _str(m['language']),
        screen: _str(m['screen']),
        returning: m['returning'] == true,
        theme: _str(m['theme']),
        sections: (m['sections'] is List) ? (m['sections'] as List).map((e) => '$e').toList() : const [],
        maxScroll: _int(m['maxScroll']),
        loadMs: m['loadMs'] == null ? null : _int(m['loadMs']),
        actions: _list(m['actions']).map((a) => VisitAction(_time(a['at']), '${a['name']}', _str(a['detail']))).toList(),
      );
}

class Stats {
  const Stats({
    required this.generatedAt,
    required this.range,
    required this.since,
    required this.visits,
    required this.returning,
    required this.avgDuration,
    required this.quickExits,
    required this.avgScroll,
    required this.avgLoadMs,
    required this.previousVisits,
    required this.previousAvgDuration,
    required this.allTimeVisits,
    this.firstVisitAt,
    required this.times,
    required this.countries,
    required this.cities,
    required this.networks,
    required this.sources,
    required this.devices,
    required this.os,
    required this.browsers,
    required this.languages,
    required this.themes,
    required this.sections,
    required this.actions,
    required this.actionDetails,
    required this.recent,
  });

  final DateTime generatedAt;
  final String range;
  final DateTime since;
  final int visits, returning, quickExits, avgScroll, avgLoadMs;
  final Duration avgDuration;
  final int previousVisits;
  final Duration previousAvgDuration;
  final int allTimeVisits;
  final DateTime? firstVisitAt;
  final List<DateTime> times;
  final List<LabelCount> countries, networks, sources, devices, os, browsers, languages, themes, sections;
  final List<CityCount> cities;
  final List<ActionCount> actions;
  final List<ActionDetail> actionDetails;
  final List<Visit> recent;

  int get newVisits => (visits - returning).clamp(0, visits);

  factory Stats.fromJson(Map<String, dynamic> j) {
    final totals = Map<String, dynamic>.from(j['totals'] as Map? ?? const {});
    final prev = Map<String, dynamic>.from(j['previous'] as Map? ?? const {});
    final all = Map<String, dynamic>.from(j['allTime'] as Map? ?? const {});
    return Stats(
      generatedAt: _time(j['generatedAt']),
      range: '${j['range'] ?? '7d'}',
      since: _time(j['since']),
      visits: _int(totals['visits']),
      returning: _int(totals['returning']),
      avgDuration: Duration(milliseconds: _int(totals['avgDurationMs'])),
      quickExits: _int(totals['quickExits']),
      avgScroll: _int(totals['avgScroll']),
      avgLoadMs: _int(totals['avgLoadMs']),
      previousVisits: _int(prev['visits']),
      previousAvgDuration: Duration(milliseconds: _int(prev['avgDurationMs'])),
      allTimeVisits: _int(all['visits']),
      firstVisitAt: all['firstVisitAt'] == null ? null : _time(all['firstVisitAt']),
      times: (j['times'] is List) ? (j['times'] as List).map(_time).toList() : const [],
      countries: LabelCount.listFrom(j['countries'], 'country'),
      cities: CityCount.listFrom(j['cities']),
      networks: LabelCount.listFrom(j['networks']),
      sources: LabelCount.listFrom(j['sources']),
      devices: LabelCount.listFrom(j['devices']),
      os: LabelCount.listFrom(j['os']),
      browsers: LabelCount.listFrom(j['browsers']),
      languages: LabelCount.listFrom(j['languages']),
      themes: LabelCount.listFrom(j['themes']),
      sections: LabelCount.listFrom(j['sections'], 'id'),
      actions: ActionCount.listFrom(j['actions']),
      actionDetails: ActionDetail.listFrom(j['actionDetails']),
      recent: _list(j['recent']).map(Visit.fromJson).toList(),
    );
  }
}
