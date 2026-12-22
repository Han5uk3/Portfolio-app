import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portfolio/data/enquiries_controller.dart';
import 'package:portfolio/data/enquiries_logic.dart';
import 'package:portfolio/data/enquiries_repository.dart';
import 'package:portfolio/push/push_service.dart';
import 'package:portfolio/ui/requests/request_detail_page.dart';
import 'package:portfolio/ui/requests/requests_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<http.BaseRequest> sent;
  late EnquiriesController controller;
  late PushService push;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    sent = [];
    final client = MockClient((req) async {
      sent.add(req);
      return http.Response('{"error":"not in tests"}', 500);
    });
    controller = EnquiriesController(repository: EnquiriesRepository(client: client));
    controller.loadSamples();
    push = PushService(controller.repo);
  });

  Future<void> pump(WidgetTester tester, Widget page, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(360 * 3, 780 * 3); // a small phone
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true, brightness: Brightness.dark, colorSchemeSeed: const Color(0xFF6CC9FF)),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: page,
    ));
    await tester.pumpAndSettle();
  }

  for (final scale in [1.0, 1.6, 2.0]) {
    testWidgets('Requests tab lays out without overflow at text size ×$scale', (tester) async {
      await pump(tester, RequestsPage(controller: controller, push: push), textScale: scale);
      expect(find.text('Hiring requests'), findsOneWidget);
      expect(find.textContaining('new requests need a look'), findsOneWidget);
      // scroll so every card gets built
      final list = find.byType(Scrollable).first;
      for (var i = 0; i < 40; i++) {
        await tester.drag(list, const Offset(0, -500));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Detail screen lays out without overflow at text size ×$scale', (tester) async {
      final id = controller.list!.enquiries.firstWhere((e) => e.phone != null && e.hasNote).id;
      await pump(tester, RequestDetailPage(controller: controller, id: id), textScale: scale);
      final list = find.byType(Scrollable).first;
      for (var i = 0; i < 20; i++) {
        await tester.drag(list, const Offset(0, -500));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a tile filters the list and tapping it again clears it', (tester) async {
    await pump(tester, RequestsPage(controller: controller, push: push));
    await tester.tap(find.text('New').first);
    await tester.pump();
    expect(controller.filter.group, StatusGroup.newOnes);
    expect(controller.visible.map((e) => e.status).toSet(), {'new'});
    await tester.tap(find.text('New').first);
    await tester.pump();
    expect(controller.filter.statuses, isEmpty);
  });

  testWidgets('nothing matching shows the Clear filters button', (tester) async {
    await pump(tester, RequestsPage(controller: controller, push: push));
    controller.setFilter(const EnquiryFilter(query: 'no such person'));
    await tester.pumpAndSettle();
    final clear = find.widgetWithText(FilledButton, 'Clear filters');
    await tester.scrollUntilVisible(clear, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('Nothing matches these filters.'), findsOneWidget);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(controller.filter.isActive, isFalse);
  });

  testWidgets('opening an unread request marks it read; changes show in the list', (tester) async {
    final unreadBefore = controller.unread;
    final e = controller.list!.enquiries.firstWhere((e) => e.unread);
    await pump(tester, RequestDetailPage(controller: controller, id: e.id));
    expect(controller.unread, unreadBefore - 1);
    expect(find.text('Reply by email'), findsOneWidget);

    await tester.tap(find.byTooltip(e.starred ? 'Remove star' : 'Star'));
    await tester.pump();
    expect(controller.byId(e.id)!.starred, !e.starred);
  });

  testWidgets('a request without a phone number has no WhatsApp or Call button', (tester) async {
    final e = controller.list!.enquiries.firstWhere((e) => e.phone == null);
    await pump(tester, RequestDetailPage(controller: controller, id: e.id));
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('Call'), findsNothing);
    expect(find.text('Copy phone'), findsNothing);
    expect(find.text('Copy email'), findsOneWidget);
  });

  testWidgets('archive from the long-press menu, then undo', (tester) async {
    await pump(tester, RequestsPage(controller: controller, push: push));
    final first = controller.visible.first;
    await tester.scrollUntilVisible(find.text(first.name), 300, scrollable: find.byType(Scrollable).first);
    await tester.longPress(find.text(first.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(controller.byId(first.id)!.status, 'archived');
    expect(controller.visible.any((e) => e.id == first.id), isFalse);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(controller.byId(first.id)!.status, first.status);
  });

  testWidgets('sample requests never reach the server', (tester) async {
    await pump(tester, RequestsPage(controller: controller, push: push));
    final e = controller.list!.enquiries.first;
    await controller.update(e.id, status: 'accepted', note: 'test', starred: true);
    await controller.markRead(e.id);
    await controller.refresh();
    await controller.delete(e.id);
    expect(sent, isEmpty);
  });
}
