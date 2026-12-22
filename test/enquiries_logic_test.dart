import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/data/enquiries_logic.dart';
import 'package:portfolio/data/enquiries_models.dart';

Enquiry make(
  String id, {
  String status = 'new',
  String kind = 'fulltime',
  bool starred = false,
  String name = 'Someone',
  String email = 'a@example.com',
  String message = '',
  String note = '',
  DateTime? at,
  DateTime? updated,
}) =>
    Enquiry(
      id: id,
      createdAt: at ?? DateTime(2026, 12, 1),
      name: name,
      email: email,
      kind: kind,
      kindLabel: EnquiryKind.byId(kind)!.label,
      message: message,
      status: status,
      statusLabel: EnquiryStatus.byId(status).label,
      note: note,
      starred: starred,
      updatedAt: updated,
    );

void main() {
  group('tile grouping', () {
    test('every status belongs to exactly one tile', () {
      for (final s in EnquiryStatus.all) {
        expect(StatusGroup.values.where((g) => g.statuses.contains(s.id)).length, 1, reason: s.id);
      }
    });

    test('counts add up per tile', () {
      final c = groupCounts({
        'new': 3,
        'reviewing': 1,
        'replied': 2,
        'in_discussion': 2,
        'accepted': 2,
        'declined': 1,
        'archived': 4,
        'mystery': 9,
      });
      expect(c[StatusGroup.newOnes], 3);
      expect(c[StatusGroup.inProgress], 5);
      expect(c[StatusGroup.accepted], 2);
      expect(c[StatusGroup.closed], 5);
    });

    test('summary sentence', () {
      expect(
        summarySentence({StatusGroup.newOnes: 3, StatusGroup.inProgress: 5, StatusGroup.accepted: 2}),
        '3 new requests need a look. 5 in progress, 2 accepted.',
      );
      expect(summarySentence({StatusGroup.newOnes: 1}), '1 new request needs a look.');
      expect(summarySentence({StatusGroup.newOnes: 0, StatusGroup.closed: 4}), 'You’re all caught up.');
      expect(summarySentence({StatusGroup.accepted: 2}), 'You’re all caught up. 2 accepted.');
    });

    test('kind split adds up to 100', () {
      final s = kindSplit({'fulltime': 3, 'freelance': 2});
      expect((s.fulltimePct, s.freelancePct), (60, 40));
      final third = kindSplit({'fulltime': 1, 'freelance': 2});
      expect(third.fulltimePct + third.freelancePct, 100);
      expect(kindSplit({}).fulltimePct, 0);
    });

    test('filter knows which tile it matches', () {
      expect(EnquiryFilter(statuses: StatusGroup.inProgress.statuses).group, StatusGroup.inProgress);
      expect(const EnquiryFilter(statuses: {'reviewing'}).group, isNull);
      expect(EnquiryFilter.none.group, isNull);
    });
  });

  group('filters and search', () {
    final items = [
      make('a', status: 'new', kind: 'fulltime', name: 'Rina Shah', email: 'rina@acme.io', message: 'Fintech in Dubai'),
      make('b', status: 'replied', kind: 'freelance', starred: true, note: 'Sent intro EMAIL'),
      make('c', status: 'archived', kind: 'freelance', name: 'Old Person'),
      make('d', status: 'accepted', kind: 'fulltime', starred: true),
      make('e', status: 'declined', kind: 'freelance'),
    ];
    List<String> ids(EnquiryFilter f) => applyFilter(items, f).map((e) => e.id).toList()..sort();

    test('All leaves out archived', () {
      expect(ids(EnquiryFilter.none), ['a', 'b', 'd', 'e']);
    });

    test('archived shows only when its chip is selected', () {
      expect(ids(const EnquiryFilter(statuses: {'archived'})), ['c']);
      expect(ids(const EnquiryFilter(statuses: {'archived', 'new'})), ['a', 'c']);
    });

    test('status chips are multi-select', () {
      expect(ids(EnquiryFilter(statuses: StatusGroup.closed.statuses)), ['c', 'e']);
    });

    test('type and starred', () {
      expect(ids(const EnquiryFilter(kind: EnquiryKind.freelance)), ['b', 'e']);
      expect(ids(const EnquiryFilter(starredOnly: true)), ['b', 'd']);
      expect(ids(const EnquiryFilter(starredOnly: true, kind: EnquiryKind.fulltime)), ['d']);
    });

    test('search matches name, email, message and note, ignoring case', () {
      expect(ids(const EnquiryFilter(query: 'rina')), ['a']);
      expect(ids(const EnquiryFilter(query: 'ACME.IO')), ['a']);
      expect(ids(const EnquiryFilter(query: 'dubai')), ['a']);
      expect(ids(const EnquiryFilter(query: 'intro email')), ['b']);
      expect(ids(const EnquiryFilter(query: '  ')), ['a', 'b', 'd', 'e']);
      expect(ids(const EnquiryFilter(query: 'old person')), isEmpty, reason: 'archived stays hidden under All');
      expect(ids(const EnquiryFilter(query: 'nobody')), isEmpty);
    });

    test('sorting', () {
      final list = [
        make('old', at: DateTime(2026, 1, 1), updated: DateTime(2026, 12, 20)),
        make('mid', at: DateTime(2026, 6, 1)),
        make('new', at: DateTime(2026, 12, 1), updated: DateTime(2026, 12, 2)),
      ];
      List<String> order(EnquirySort s) => applyFilter(list, EnquiryFilter(sort: s)).map((e) => e.id).toList();
      expect(order(EnquirySort.newest), ['new', 'mid', 'old']);
      expect(order(EnquirySort.oldest), ['old', 'mid', 'new']);
      expect(order(EnquirySort.updated), ['old', 'new', 'mid']);
    });

    test('clearing keeps the sort; saved filters skip the search text', () {
      const f = EnquiryFilter(
        statuses: {'new'},
        kind: EnquiryKind.fulltime,
        starredOnly: true,
        query: 'rina',
        sort: EnquirySort.oldest,
      );
      expect(f.isActive, isTrue);
      expect(f.cleared().isActive, isFalse);
      expect(f.cleared().sort, EnquirySort.oldest);

      final restored = EnquiryFilter.fromJson(f.toJson());
      expect(restored.statuses, {'new'});
      expect(restored.kind, EnquiryKind.fulltime);
      expect(restored.starredOnly, isTrue);
      expect(restored.sort, EnquirySort.oldest);
      expect(restored.query, '');
      expect(EnquiryFilter.fromJson({'sort': 'bogus', 'kind': 'bogus'}).sort, EnquirySort.newest);
    });
  });

  group('week bucketing', () {
    final now = DateTime(2026, 12, 23, 15); // a Wednesday

    test('weeks start on Monday', () {
      expect(startOfWeek(now), DateTime(2026, 12, 21));
      expect(startOfWeek(DateTime(2026, 12, 21, 0, 0)), DateTime(2026, 12, 21));
      expect(startOfWeek(DateTime(2026, 12, 20, 23, 59)), DateTime(2026, 12, 14));
    });

    test('12 buckets, oldest first, the last is this week', () {
      final w = weeklyCounts(const [], now: now);
      expect(w.length, 12);
      expect(w.last.start, DateTime(2026, 12, 21));
      expect(w.first.start, DateTime(2026, 10, 5));
      expect(w.every((b) => b.count == 0), isTrue);
    });

    test('counts land in the right week and old ones are dropped', () {
      final w = weeklyCounts([
        DateTime(2026, 12, 23, 9), // this week
        DateTime(2026, 12, 21, 0, 1), // this week, Monday
        DateTime(2026, 12, 20, 23), // last week, Sunday night
        DateTime(2026, 10, 5, 8), // first bucket
        DateTime(2026, 10, 4, 8), // too old
        DateTime(2027, 1, 1), // in the future
      ], now: now);
      expect(w[11].count, 2);
      expect(w[10].count, 1);
      expect(w[0].count, 1);
      expect(w.fold<int>(0, (n, b) => n + b.count), 4);
    });

    test('works across a year boundary', () {
      final w = weeklyCounts([DateTime(2026, 12, 31), DateTime(2027, 1, 3)], now: DateTime(2027, 1, 2));
      expect(w.last.start, DateTime(2026, 12, 28));
      expect(w.last.count, 2);
    });
  });
}
