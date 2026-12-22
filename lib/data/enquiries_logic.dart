import 'enquiries_models.dart';

/* ── Groups for the four overview tiles ─────────────────── */

enum StatusGroup {
  newOnes('New', {'new'}),
  inProgress('In progress', {'reviewing', 'replied', 'in_discussion'}),
  accepted('Accepted', {'accepted'}),
  closed('Declined or archived', {'declined', 'archived'});

  const StatusGroup(this.label, this.statuses);
  final String label;
  final Set<String> statuses;

  static StatusGroup? of(String status) {
    for (final g in values) {
      if (g.statuses.contains(status)) return g;
    }
    return null;
  }
}

Map<StatusGroup, int> groupCounts(Map<String, int> byStatus) {
  final out = {for (final g in StatusGroup.values) g: 0};
  byStatus.forEach((status, n) {
    final g = StatusGroup.of(status);
    if (g != null) out[g] = out[g]! + n;
  });
  return out;
}

// e.g. "3 new requests need a look. 5 in progress, 2 accepted."
String summarySentence(Map<StatusGroup, int> c) {
  final fresh = c[StatusGroup.newOnes] ?? 0;
  final progress = c[StatusGroup.inProgress] ?? 0;
  final accepted = c[StatusGroup.accepted] ?? 0;
  final first = fresh == 0
      ? 'You’re all caught up.'
      : fresh == 1
          ? '1 new request needs a look.'
          : '$fresh new requests need a look.';
  final rest = [
    if (progress > 0) '$progress in progress',
    if (accepted > 0) '$accepted accepted',
  ];
  return rest.isEmpty ? first : '$first ${_cap(rest.join(', '))}.';
}

String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

// rounded so they still add up to 100
({int fulltime, int freelance, int fulltimePct, int freelancePct}) kindSplit(Map<String, int> byKind) {
  final f = byKind[EnquiryKind.fulltime.id] ?? 0;
  final l = byKind[EnquiryKind.freelance.id] ?? 0;
  final sum = f + l;
  final fp = sum == 0 ? 0 : (f * 100 / sum).round();
  return (fulltime: f, freelance: l, fulltimePct: fp, freelancePct: sum == 0 ? 0 : 100 - fp);
}

/* ── Filters, search and sort ───────────────────────────── */

enum EnquirySort {
  newest('Newest first'),
  oldest('Oldest first'),
  updated('Recently updated');

  const EnquirySort(this.label);
  final String label;
}

class EnquiryFilter {
  const EnquiryFilter({
    this.statuses = const {},
    this.kind,
    this.starredOnly = false,
    this.query = '',
    this.sort = EnquirySort.newest,
  });

  // empty = All (archived hidden)
  final Set<String> statuses;

  // null = any
  final EnquiryKind? kind;
  final bool starredOnly;
  final String query;
  final EnquirySort sort;

  static const none = EnquiryFilter();

  bool get isActive => statuses.isNotEmpty || kind != null || starredOnly || query.trim().isNotEmpty;

  StatusGroup? get group {
    for (final g in StatusGroup.values) {
      if (statuses.length == g.statuses.length && statuses.containsAll(g.statuses)) return g;
    }
    return null;
  }

  EnquiryFilter copyWith({
    Set<String>? statuses,
    EnquiryKind? Function()? kind,
    bool? starredOnly,
    String? query,
    EnquirySort? sort,
  }) =>
      EnquiryFilter(
        statuses: statuses ?? this.statuses,
        kind: kind == null ? this.kind : kind(),
        starredOnly: starredOnly ?? this.starredOnly,
        query: query ?? this.query,
        sort: sort ?? this.sort,
      );

  // keeps sort
  EnquiryFilter cleared() => EnquiryFilter(sort: sort);

  // search text isn't saved on purpose, it would quietly hide stuff next launch
  Map<String, dynamic> toJson() => {
        'statuses': statuses.toList(),
        'kind': kind?.id,
        'starredOnly': starredOnly,
        'sort': sort.name,
      };

  factory EnquiryFilter.fromJson(Map<String, dynamic> j) => EnquiryFilter(
        statuses: (j['statuses'] is List ? j['statuses'] as List : const []).map((e) => '$e').toSet(),
        kind: EnquiryKind.byId(j['kind'] as String?),
        starredOnly: j['starredOnly'] == true,
        sort: EnquirySort.values.firstWhere((s) => s.name == j['sort'], orElse: () => EnquirySort.newest),
      );
}

bool matchesQuery(Enquiry e, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return e.name.toLowerCase().contains(q) ||
      e.email.toLowerCase().contains(q) ||
      e.message.toLowerCase().contains(q) ||
      e.note.toLowerCase().contains(q);
}

bool matchesFilter(Enquiry e, EnquiryFilter f) {
  if (f.statuses.isEmpty ? e.archived : !f.statuses.contains(e.status)) return false;
  if (f.kind != null && e.kind != f.kind!.id) return false;
  if (f.starredOnly && !e.starred) return false;
  return matchesQuery(e, f.query);
}

List<Enquiry> applyFilter(Iterable<Enquiry> items, EnquiryFilter f) {
  final out = items.where((e) => matchesFilter(e, f)).toList();
  switch (f.sort) {
    case EnquirySort.newest:
      out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    case EnquirySort.oldest:
      out.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    case EnquirySort.updated:
      out.sort((a, b) => b.lastActivity.compareTo(a.lastActivity));
  }
  return out;
}

/* ── Requests over time ─────────────────────────────────── */

class WeekCount {
  const WeekCount(this.start, this.count);

  final DateTime start;
  final int count;
}

DateTime startOfWeek(DateTime t) {
  final local = t.toLocal();
  return DateTime(local.year, local.month, local.day - (local.weekday - DateTime.monday));
}

// Weekly buckets (Mon-Sun, local time), oldest first. Last one is this week.
List<WeekCount> weeklyCounts(Iterable<DateTime> times, {required DateTime now, int weeks = 12}) {
  final thisWeek = startOfWeek(now);
  // calendar math instead of Duration so DST can't shift a bucket
  final starts = [
    for (var i = weeks - 1; i >= 0; i--) DateTime(thisWeek.year, thisWeek.month, thisWeek.day - 7 * i),
  ];
  final counts = List<int>.filled(weeks, 0);
  for (final t in times) {
    final w = startOfWeek(t);
    final i = starts.indexOf(w);
    if (i >= 0) counts[i]++;
  }
  return [for (var i = 0; i < weeks; i++) WeekCount(starts[i], counts[i])];
}
