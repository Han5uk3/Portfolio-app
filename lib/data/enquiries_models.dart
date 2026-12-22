// The worker calls these enquiries, the UI calls them hiring requests.

import 'dart:ui' show Brightness, Color;

int _int(dynamic v) => v is num ? v.round() : int.tryParse('$v') ?? 0;
int? _intOrNull(dynamic v) => v == null ? null : (v is num ? v.round() : int.tryParse('$v'));
String _string(dynamic v) => v is String ? v : (v == null ? '' : '$v');
String? _str(dynamic v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
DateTime? _time(dynamic v) {
  final ms = _intOrNull(v);
  return ms == null || ms <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms);
}

Map<String, int> _counts(dynamic v) => v is Map ? {for (final e in v.entries) '${e.key}': _int(e.value)} : {};

class EnquiryStatus {
  const EnquiryStatus(this.id, this.label, this._dark, this._light);
  final String id;
  final String label;
  final Color _dark;
  final Color _light;

  Color color(Brightness b) => b == Brightness.dark ? _dark : _light;

  static const newOne = EnquiryStatus('new', 'New', Color(0xFF6CC9FF), Color(0xFF0A62B0));
  static const reviewing = EnquiryStatus('reviewing', 'Reviewing', Color(0xFFFFC861), Color(0xFF8A5300));
  static const replied = EnquiryStatus('replied', 'Replied', Color(0xFFC3B1FF), Color(0xFF5B3FC4));
  static const inDiscussion = EnquiryStatus('in_discussion', 'In discussion', Color(0xFF5EE0CC), Color(0xFF00695C));
  static const accepted = EnquiryStatus('accepted', 'Accepted', Color(0xFF7BE8A6), Color(0xFF1B6E34));
  static const declined = EnquiryStatus('declined', 'Declined', Color(0xFFFF9C94), Color(0xFFB3261E));
  static const archived = EnquiryStatus('archived', 'Archived', Color(0xFFA3A9B3), Color(0xFF5A6069));

  static const all = [newOne, reviewing, replied, inDiscussion, accepted, declined, archived];

  static EnquiryStatus byId(String id) =>
      all.firstWhere((s) => s.id == id, orElse: () => EnquiryStatus(id, _humanize(id), archived._dark, archived._light));

  // same colours, labels from the worker if it sent any
  EnquiryStatus withLabel(String? label) =>
      label == null || label.trim().isEmpty ? this : EnquiryStatus(id, label.trim(), _dark, _light);

  @override
  bool operator ==(Object other) => other is EnquiryStatus && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

String _humanize(String id) {
  final s = id.replaceAll('_', ' ').trim();
  return s.isEmpty ? 'Unknown' : '${s[0].toUpperCase()}${s.substring(1)}';
}

enum EnquiryKind {
  fulltime('fulltime', 'Full-time role'),
  freelance('freelance', 'Freelance project');

  const EnquiryKind(this.id, this.label);
  final String id;
  final String label;

  static EnquiryKind? byId(String? id) => switch (id) { 'fulltime' => fulltime, 'freelance' => freelance, _ => null };
}

class Enquiry {
  const Enquiry({
    required this.id,
    required this.createdAt,
    required this.name,
    required this.email,
    this.phone,
    required this.kind,
    required this.kindLabel,
    required this.message,
    this.country,
    this.city,
    this.readAt,
    required this.status,
    required this.statusLabel,
    this.note = '',
    this.starred = false,
    this.updatedAt,
  });

  final String id;
  final DateTime createdAt;
  final String name;
  final String email;
  final String? phone;
  final String kind; // 'fulltime' | 'freelance'
  final String kindLabel;
  final String message;
  final String? country; // ISO code
  final String? city;
  final DateTime? readAt;
  final String status;
  final String statusLabel;
  final String note;
  final bool starred;
  final DateTime? updatedAt;

  bool get unread => readAt == null;
  bool get hasNote => note.trim().isNotEmpty;
  bool get archived => status == EnquiryStatus.archived.id;
  String get firstName {
    final n = name.trim().split(RegExp(r'\s+')).first;
    return n.isEmpty ? 'there' : n;
  }

  DateTime get lastActivity => updatedAt ?? createdAt;

  factory Enquiry.fromJson(Map<String, dynamic> m) {
    final kind = _string(m['kind']);
    final status = _str(m['status']) ?? EnquiryStatus.newOne.id;
    return Enquiry(
      id: _string(m['id']),
      createdAt: _time(m['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      name: _str(m['name']) ?? 'Someone',
      email: _string(m['email']).trim(),
      phone: _str(m['phone']),
      kind: kind,
      kindLabel: _str(m['kindLabel']) ?? EnquiryKind.byId(kind)?.label ?? _humanize(kind),
      message: _string(m['message']).trim(),
      country: _str(m['country'])?.toUpperCase(),
      city: _str(m['city']),
      readAt: _time(m['readAt']),
      status: status,
      statusLabel: _str(m['statusLabel']) ?? EnquiryStatus.byId(status).label,
      note: _string(m['note']),
      starred: m['starred'] == true,
      updatedAt: _time(m['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'name': name,
        'email': email,
        'phone': phone,
        'kind': kind,
        'kindLabel': kindLabel,
        'message': message,
        'country': country,
        'city': city,
        'readAt': readAt?.millisecondsSinceEpoch,
        'status': status,
        'statusLabel': statusLabel,
        'note': note,
        'starred': starred,
        'updatedAt': updatedAt?.millisecondsSinceEpoch,
      };

  static const _keep = Object();

  Enquiry copyWith({
    Object? readAt = _keep,
    String? status,
    String? statusLabel,
    String? note,
    bool? starred,
    Object? updatedAt = _keep,
  }) =>
      Enquiry(
        id: id,
        createdAt: createdAt,
        name: name,
        email: email,
        phone: phone,
        kind: kind,
        kindLabel: kindLabel,
        message: message,
        country: country,
        city: city,
        readAt: identical(readAt, _keep) ? this.readAt : readAt as DateTime?,
        status: status ?? this.status,
        statusLabel: statusLabel ?? (status == null ? this.statusLabel : EnquiryStatus.byId(status).label),
        note: note ?? this.note,
        starred: starred ?? this.starred,
        updatedAt: identical(updatedAt, _keep) ? this.updatedAt : updatedAt as DateTime?,
      );
}

class EnquiryList {
  const EnquiryList({
    required this.generatedAt,
    required this.unread,
    required this.total,
    required this.statuses,
    required this.byStatus,
    required this.byKind,
    required this.enquiries,
  });

  final DateTime generatedAt;
  final int unread;
  final int total;
  final List<EnquiryStatus> statuses;
  final Map<String, int> byStatus;
  final Map<String, int> byKind;
  final List<Enquiry> enquiries; // newest first

  static final empty = EnquiryList(
    generatedAt: DateTime.fromMillisecondsSinceEpoch(0),
    unread: 0,
    total: 0,
    statuses: EnquiryStatus.all,
    byStatus: const {},
    byKind: const {},
    enquiries: const [],
  );

  EnquiryStatus status(String id) {
    for (final s in statuses) {
      if (s.id == id) return s;
    }
    return EnquiryStatus.byId(id);
  }

  bool get hasMore => enquiries.length < total;

  factory EnquiryList.fromJson(Map<String, dynamic> j) {
    final enquiries = (j['enquiries'] is List ? j['enquiries'] as List : const [])
        .whereType<Map>()
        .map((e) => Enquiry.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.id.isNotEmpty)
        .toList();
    final serverStatuses = (j['statuses'] is List ? j['statuses'] as List : const [])
        .whereType<Map>()
        .map((m) => (id: _str(m['id']), label: _str(m['label'])))
        .where((s) => s.id != null)
        .map((s) => EnquiryStatus.byId(s.id!).withLabel(s.label))
        .toList();
    final counts = j['counts'] is Map ? j['counts'] as Map : const {};
    return EnquiryList(
      generatedAt: _time(j['generatedAt']) ?? DateTime.now(),
      unread: _int(j['unread']),
      total: j['total'] == null ? enquiries.length : _int(j['total']),
      statuses: serverStatuses.isEmpty ? EnquiryStatus.all : serverStatuses,
      byStatus: _counts(counts['byStatus']),
      byKind: _counts(counts['byKind']),
      enquiries: enquiries,
    );
  }

  Map<String, dynamic> toJson() => {
        'generatedAt': generatedAt.millisecondsSinceEpoch,
        'unread': unread,
        'total': total,
        'statuses': [for (final s in statuses) {'id': s.id, 'label': s.label}],
        'counts': {'byStatus': byStatus, 'byKind': byKind},
        'enquiries': [for (final e in enquiries) e.toJson()],
      };

  EnquiryList copyWith({
    int? unread,
    int? total,
    Map<String, int>? byStatus,
    Map<String, int>? byKind,
    List<Enquiry>? enquiries,
  }) =>
      EnquiryList(
        generatedAt: generatedAt,
        unread: unread ?? this.unread,
        total: total ?? this.total,
        statuses: statuses,
        byStatus: byStatus ?? this.byStatus,
        byKind: byKind ?? this.byKind,
        enquiries: enquiries ?? this.enquiries,
      );

  // Swap in the updated request and fix the totals locally.
  EnquiryList replace(Enquiry updated) {
    final i = enquiries.indexWhere((e) => e.id == updated.id);
    if (i < 0) return add(updated);
    final old = enquiries[i];
    final list = [...enquiries]..[i] = updated;
    final byStatus = Map<String, int>.from(this.byStatus);
    if (old.status != updated.status) {
      byStatus[old.status] = ((byStatus[old.status] ?? 0) - 1).clamp(0, 1 << 30);
      byStatus[updated.status] = (byStatus[updated.status] ?? 0) + 1;
    }
    final unread = (this.unread - _countsAsUnread(old) + _countsAsUnread(updated)).clamp(0, 1 << 30);
    return copyWith(enquiries: list, byStatus: byStatus, unread: unread);
  }

  // Only bump the totals if it's newer than everything loaded, otherwise the
  // worker already counted it.
  EnquiryList add(Enquiry e) {
    final list = [...enquiries, e]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final isNew = enquiries.isEmpty || e.createdAt.isAfter(generatedAt);
    if (!isNew) return copyWith(enquiries: list);
    return copyWith(
      enquiries: list,
      total: total + 1,
      unread: unread + _countsAsUnread(e),
      byStatus: {...byStatus, e.status: (byStatus[e.status] ?? 0) + 1},
      byKind: {...byKind, e.kind: (byKind[e.kind] ?? 0) + 1},
    );
  }

  EnquiryList remove(String id) {
    final i = enquiries.indexWhere((e) => e.id == id);
    if (i < 0) return this;
    final old = enquiries[i];
    return copyWith(
      enquiries: [...enquiries]..removeAt(i),
      total: (total - 1).clamp(0, 1 << 30),
      unread: (unread - _countsAsUnread(old)).clamp(0, 1 << 30),
      byStatus: {...byStatus, old.status: ((byStatus[old.status] ?? 0) - 1).clamp(0, 1 << 30)},
      byKind: {...byKind, old.kind: ((byKind[old.kind] ?? 0) - 1).clamp(0, 1 << 30)},
    );
  }

  EnquiryList appendOlder(EnquiryList older) {
    final seen = {for (final e in enquiries) e.id};
    return EnquiryList(
      generatedAt: generatedAt,
      unread: unread,
      total: total,
      statuses: statuses,
      byStatus: byStatus,
      byKind: byKind,
      enquiries: [...enquiries, ...older.enquiries.where((e) => !seen.contains(e.id))],
    );
  }

  // for sample data
  factory EnquiryList.fromItems(List<Enquiry> items) {
    final byStatus = <String, int>{};
    final byKind = <String, int>{};
    for (final e in items) {
      byStatus[e.status] = (byStatus[e.status] ?? 0) + 1;
      byKind[e.kind] = (byKind[e.kind] ?? 0) + 1;
    }
    return EnquiryList(
      generatedAt: DateTime.now(),
      unread: items.fold(0, (n, e) => n + _countsAsUnread(e)),
      total: items.length,
      statuses: EnquiryStatus.all,
      byStatus: byStatus,
      byKind: byKind,
      enquiries: [...items]..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
    );
  }

  // same rule as the worker
  static int _countsAsUnread(Enquiry e) => e.unread && !e.archived ? 1 : 0;
}
