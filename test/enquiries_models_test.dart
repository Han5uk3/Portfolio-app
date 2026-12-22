import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/data/enquiries_models.dart';

Map<String, dynamic> briefResponse() => {
      'generatedAt': 1797967036400,
      'unread': 1,
      'total': 2,
      'statuses': [
        {'id': 'new', 'label': 'New'},
        {'id': 'reviewing', 'label': 'Reviewing'},
        {'id': 'replied', 'label': 'Replied'},
        {'id': 'in_discussion', 'label': 'In discussion'},
        {'id': 'accepted', 'label': 'Accepted'},
        {'id': 'declined', 'label': 'Declined'},
        {'id': 'archived', 'label': 'Archived'},
      ],
      'counts': {
        'byStatus': {'new': 1, 'replied': 1},
        'byKind': {'fulltime': 1, 'freelance': 1},
      },
      'enquiries': [
        {
          'id': '9dd8030a-7bcf-46b1-91e0-ca5d2ae4f3e5',
          'createdAt': 1797967036238,
          'name': 'Rina Shah',
          'email': 'rina@acme.io',
          'phone': '+971 50 123 4567',
          'kind': 'fulltime',
          'kindLabel': 'Full-time role',
          'message': 'We are hiring a mobile engineer for our fintech team in Dubai.',
          'country': 'AE',
          'city': 'Dubai',
          'readAt': 1797967036329,
          'status': 'replied',
          'statusLabel': 'Replied',
          'note': 'Sent intro email, waiting',
          'starred': true,
          'updatedAt': 1797967036329,
        },
        {
          'id': 'b2',
          'createdAt': 1797960000000,
          'name': 'Tom',
          'email': 'tom@example.org',
          'phone': null,
          'kind': 'freelance',
          'kindLabel': 'Freelance project',
          'message': 'Small app please',
          'country': null,
          'city': null,
          'readAt': null,
          'status': 'new',
          'statusLabel': 'New',
          'note': '',
          'starred': false,
          'updatedAt': null,
        },
      ],
    };

void main() {
  group('EnquiryList.fromJson', () {
    test('parses the example response from the brief', () {
      final l = EnquiryList.fromJson(briefResponse());
      expect(l.unread, 1);
      expect(l.total, 2);
      expect(l.statuses.length, 7);
      expect(l.status('in_discussion').label, 'In discussion');
      expect(l.byStatus, {'new': 1, 'replied': 1});
      expect(l.byKind, {'fulltime': 1, 'freelance': 1});
      expect(l.hasMore, isFalse);

      final e = l.enquiries.first;
      expect(e.id, '9dd8030a-7bcf-46b1-91e0-ca5d2ae4f3e5');
      expect(e.name, 'Rina Shah');
      expect(e.phone, '+971 50 123 4567');
      expect(e.kind, 'fulltime');
      expect(e.kindLabel, 'Full-time role');
      expect(e.country, 'AE');
      expect(e.city, 'Dubai');
      expect(e.createdAt, DateTime.fromMillisecondsSinceEpoch(1797967036238));
      expect(e.unread, isFalse);
      expect(e.starred, isTrue);
      expect(e.hasNote, isTrue);
      expect(e.status, 'replied');
      expect(e.firstName, 'Rina');
    });

    test('handles null fields', () {
      final e = EnquiryList.fromJson(briefResponse()).enquiries[1];
      expect(e.phone, isNull);
      expect(e.country, isNull);
      expect(e.city, isNull);
      expect(e.readAt, isNull);
      expect(e.updatedAt, isNull);
      expect(e.unread, isTrue);
      expect(e.hasNote, isFalse);
      expect(e.lastActivity, e.createdAt);
    });

    test('fills in missing labels and statuses from the built-in list', () {
      final l = EnquiryList.fromJson({
        'enquiries': [
          {'id': 'x', 'createdAt': 1, 'name': '  ', 'kind': 'freelance', 'status': 'in_discussion', 'phone': '   '},
        ],
      });
      expect(l.statuses, EnquiryStatus.all);
      expect(l.total, 1);
      final e = l.enquiries.single;
      expect(e.name, 'Someone');
      expect(e.kindLabel, 'Freelance project');
      expect(e.statusLabel, 'In discussion');
      expect(e.phone, isNull, reason: 'blank phone counts as no phone');
      expect(e.note, '');
      expect(e.starred, isFalse);
    });

    test('unknown status gets a readable label and a neutral colour', () {
      final s = EnquiryStatus.byId('on_hold');
      expect(s.label, 'On hold');
    });

    test('survives garbage', () {
      final l = EnquiryList.fromJson({'enquiries': 'nope', 'counts': 3, 'statuses': null});
      expect(l.enquiries, isEmpty);
      expect(l.byStatus, isEmpty);
      expect(l.statuses, EnquiryStatus.all);
    });

    test('round-trips through toJson for the cache', () {
      final l = EnquiryList.fromJson(briefResponse());
      final again = EnquiryList.fromJson(l.toJson());
      expect(again.unread, l.unread);
      expect(again.total, l.total);
      expect(again.byStatus, l.byStatus);
      expect(again.enquiries.length, 2);
      expect(again.enquiries.first.toJson(), l.enquiries.first.toJson());
      expect(again.enquiries[1].toJson(), l.enquiries[1].toJson());
    });
  });

  group('EnquiryList keeps totals in step', () {
    test('changing status moves the count and archiving an unread one lowers unread', () {
      final l = EnquiryList.fromJson(briefResponse());
      final tom = l.enquiries[1];
      final archived = l.replace(tom.copyWith(status: 'archived'));
      expect(archived.byStatus['new'], 0);
      expect(archived.byStatus['archived'], 1);
      expect(archived.unread, 0);
      expect(archived.enquiries[1].statusLabel, 'Archived');

      final back = archived.replace(archived.enquiries[1].copyWith(status: 'new'));
      expect(back.unread, 1);
    });

    test('marking read lowers unread', () {
      final l = EnquiryList.fromJson(briefResponse());
      final read = l.replace(l.enquiries[1].copyWith(readAt: DateTime.now()));
      expect(read.unread, 0);
      expect(read.enquiries[1].unread, isFalse);
    });

    test('remove updates every total', () {
      final l = EnquiryList.fromJson(briefResponse()).remove('b2');
      expect(l.total, 1);
      expect(l.unread, 0);
      expect(l.byStatus['new'], 0);
      expect(l.byKind['freelance'], 0);
    });

    test('appendOlder skips duplicates', () {
      final l = EnquiryList.fromJson(briefResponse());
      final more = l.appendOlder(EnquiryList.fromJson(briefResponse()));
      expect(more.enquiries.length, 2);
    });

    test('copyWith can clear readAt and updatedAt', () {
      final e = EnquiryList.fromJson(briefResponse()).enquiries.first;
      final cleared = e.copyWith(readAt: null, updatedAt: null);
      expect(cleared.readAt, isNull);
      expect(cleared.updatedAt, isNull);
      expect(e.copyWith().readAt, e.readAt);
    });
  });
}
