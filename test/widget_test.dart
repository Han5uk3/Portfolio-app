import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/data/models.dart';
import 'package:portfolio/util/describe.dart';

void main() {
  test('parses a stats response', () {
    final s = Stats.fromJson({
      'generatedAt': 1797955825119,
      'range': '7d',
      'since': 1797351025119,
      'totals': {'visits': 3, 'returning': 1, 'avgDurationMs': 33667, 'quickExits': 2, 'avgScroll': 36, 'avgLoadMs': 807},
      'previous': {'visits': 0, 'avgDurationMs': 0},
      'allTime': {'visits': 3, 'firstVisitAt': 1797955825119},
      'times': [1797955825119],
      'countries': [{'country': 'IN', 'visits': 3}],
      'cities': [{'city': 'Kochi', 'region': 'Kerala', 'country': 'IN', 'visits': 3}],
      'sources': [{'label': 'LinkedIn', 'visits': 2}],
      'sections': [{'id': 'contact', 'visits': 1}],
      'actions': [{'name': 'hire_me', 'count': 1, 'visits': 1}],
      'recent': [
        {
          'id': 'abc',
          'startedAt': 1797955825119,
          'lastSeen': 1797955825119,
          'durationMs': 95000,
          'country': 'IN',
          'city': 'Kochi',
          'device': 'Phone',
          'os': 'Android',
          'returning': true,
          'sections': ['work', 'contact'],
          'actions': [{'at': 1797955825190, 'name': 'discuss_role'}],
        }
      ],
    });
    expect(s.visits, 3);
    expect(s.newVisits, 2);
    expect(s.recent.single.actions.single.name, 'discuss_role');
    expect(place(city: 'Kochi', region: 'Kerala', country: 'IN'), 'Kochi, Kerala, India');
    expect(deviceSentence('Phone', 'Android'), 'an Android phone');
    expect(duration(const Duration(seconds: 95)), '1m 35s');
  });
}
