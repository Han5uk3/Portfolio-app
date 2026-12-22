import 'package:flutter/material.dart';

import '../data/enquiries_controller.dart';
import '../push/push_service.dart';
import 'home_page.dart';
import 'requests/requests_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller, required this.push, required this.navigatorKey});
  final EnquiriesController controller;
  final PushService push;
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    widget.push.target.addListener(_onTarget);
    // back from system settings, permission may have changed
    _lifecycle = AppLifecycleListener(onResume: widget.push.refreshPermission);
    // a notification might have come in before we were mounted
    WidgetsBinding.instance.addPostFrameCallback((_) => _onTarget());
  }

  @override
  void dispose() {
    widget.push.target.removeListener(_onTarget);
    _lifecycle.dispose();
    super.dispose();
  }

  void _onTarget() {
    final target = widget.push.target.value;
    if (target == null || !mounted) return;
    widget.push.target.value = null;
    final nav = widget.navigatorKey.currentState;
    nav?.popUntil((r) => r.isFirst);
    setState(() => _tab = 1);
    final id = target.enquiryId;
    if (id != null && nav != null) RequestsPage.openDetail(nav.context, widget.controller, id);
    // in case another one came in meanwhile
    widget.controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: [
        const HomePage(),
        RequestsPage(controller: widget.controller, push: widget.push),
      ]),
      bottomNavigationBar: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final unread = widget.controller.unread;
          return NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights),
                label: 'Visitors',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text(unread > 99 ? '99+' : '$unread'),
                  child: const Icon(Icons.work_outline),
                ),
                selectedIcon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text(unread > 99 ? '99+' : '$unread'),
                  child: const Icon(Icons.work),
                ),
                label: 'Requests',
                tooltip: unread > 0 ? 'Requests, $unread unread' : 'Requests',
              ),
            ],
          );
        },
      ),
    );
  }
}
