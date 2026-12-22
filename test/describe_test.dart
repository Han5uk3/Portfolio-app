import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/util/describe.dart';
import 'package:portfolio/util/time_zones.dart';

void main() {
  test('section order and names match the website', () {
    expect(sectionOrder, ['top', 'work', 'experience', 'skills', 'services', 'about', 'contact']);
    expect(sectionOrder.map(sectionName).toList(),
        ['Top of the page', 'My works', 'Experience', 'Skills', 'How I can help', 'About', 'Contact']);
    expect(sectionName('github'), 'GitHub', reason: 'kept for older visits');
  });

  test('action names', () {
    expect(actionName('project_details', 'Qibla Finder'), 'Read the details of Qibla Finder');
    expect(actionName('project_details'), 'Read an app’s details');
    expect(actionName('photo_open'), 'Opened your profile card');
    expect(actionName('whatsapp'), 'Opened WhatsApp to message you');
    expect(actionName('email_click', 'contact'), 'Clicked your email address (from Contact)');
    expect(actionName('email_click', 'profile card'), 'Clicked your email address (from the profile card)');
    expect(actionName('email_click', 'hire page'), 'Clicked your email address (from the Hire me page)');
    expect(actionName('email_click'), 'Clicked your email address');
    expect(actionName('hire_me', 'nav'), 'Clicked “Hire me” (top bar)');
    expect(actionName('hire_me', 'hero'), 'Clicked “Hire me” (top of the page)');
    expect(actionName('hire_me', 'profile card'), 'Clicked “Hire me” (profile card)');
    expect(actionName('hire_me'), 'Clicked “Hire me”');
    expect(actionName('discuss_role'), 'Opened the form for a full-time role');
    expect(actionName('start_project'), 'Opened the form for a freelance project');
    expect(actionName('phone'), 'Tapped your phone number');
    expect(actionName('email_copy'), 'Copied your email address');
  });

  test('contact actions', () {
    expect(contactActions,
        {'discuss_role', 'start_project', 'email_click', 'email_copy', 'phone', 'whatsapp', 'linkedin'});
  });

  test('page names', () {
    expect(pageName('/hire'), 'Hire me page');
    expect(pageName('/hire/'), 'Hire me page');
    expect(pageName('/hire?type=freelance'), 'Hire me page');
    expect(pageName('/'), 'Home page');
    expect(pageName(null), 'Home page');
    expect(pageName('/blog'), '/blog');
  });

  test('full date', () {
    final t = DateTime(2020, 12, 22, 23, 40);
    expect(fullDateTime(t), 'Tue 22 Dec 2020, 11:40 PM');
  });

  test('time where the sender is', () {
    final utc = DateTime.utc(2026, 12, 22, 19, 40);
    final dubai = timeThere(utc, country: 'AE')!;
    expect((dubai.hour, dubai.minute), (23, 40));
    final london = timeThere(DateTime.utc(2026, 7, 1, 12), country: 'GB')!;
    expect(london.hour, 13, reason: 'summer time');
    expect(timeThere(utc, country: 'US'), isNull, reason: 'several zones and no city');
    expect(timeThere(utc, country: 'US', city: 'Seattle')!.hour, 11);
    expect(timeThere(utc), isNull);
  });
}
