import 'package:flutter/material.dart';

import '../../data/enquiries_controller.dart';
import '../../push/push_service.dart';
import '../../util/describe.dart' as d;
import '../widgets.dart';
import 'request_card.dart';
import 'request_detail_page.dart';
import 'request_filters.dart';
import 'requests_overview.dart';
import 'settings_sheet.dart';

class RequestsPage extends StatelessWidget {
  const RequestsPage({super.key, required this.controller, required this.push});
  final EnquiriesController controller;
  final PushService push;

  static void openDetail(BuildContext context, EnquiriesController controller, String id) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => RequestDetailPage(controller: controller, id: id)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final t = Theme.of(context);
        final c = controller;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 20,
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Hiring requests', style: TextStyle(fontWeight: FontWeight.w700)),
              Text(
                c.sampleMode
                    ? 'Showing sample requests'
                    : c.loading
                        ? 'Updating…'
                        : c.fetchedAt == null
                            ? 'From the Hire me form'
                            : 'Updated ${d.ago(c.fetchedAt!)} · ${d.clock(c.fetchedAt!)}',
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ]),
            actions: [
              if (c.loading)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else
                IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: c.refresh),
              IconButton(
                tooltip: 'Notification settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => showRequestsSettings(context, controller: c, push: push),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: c.refresh,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: _body(context),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context) {
    final c = controller;
    final list = c.list;
    final header = <Widget>[
      if (c.sampleMode) const _SampleBanner(),
      _PermissionBanner(push: push),
      if (c.error != null) ...[ErrorCard(message: c.error!, onRetry: c.refresh), const SizedBox(height: 12)],
    ];

    if (list == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          ...header,
          if (c.loading) const Padding(padding: EdgeInsets.only(top: 120), child: Center(child: CircularProgressIndicator())),
        ],
      );
    }

    if (list.enquiries.isEmpty && list.total == 0) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          ...header,
          const SizedBox(height: 24),
          const _EmptyState(
            icon: Icons.inbox_outlined,
            title: 'No hiring requests yet',
            text: 'When someone uses the Hire me form on your website, it appears here and you get a notification.',
          ),
        ],
      );
    }

    final visible = c.visible;
    final top = <Widget>[
      ...header,
      const SizedBox(height: 8),
      RequestsOverview(list: list, filter: c.filter, onFilter: c.setFilter),
      Block(
        title: 'Requests',
        child: RequestFilters(filter: c.filter, statuses: c.statuses, onChanged: c.setFilter),
      ),
      const SizedBox(height: 4),
      if (visible.isEmpty)
        _EmptyState(
          icon: Icons.filter_alt_off_outlined,
          title: 'Nothing matches these filters.',
          action: c.filter.isActive
              ? FilledButton.tonal(onPressed: () => c.setFilter(c.filter.cleared()), child: const Text('Clear filters'))
              : null,
        ),
    ];

    final footer = <Widget>[
      if (c.canLoadOlder)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Center(
            child: c.loadingOlder
                ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())
                : OutlinedButton.icon(
                    onPressed: c.loadOlder,
                    icon: const Icon(Icons.expand_more),
                    label: Text('Load older (${list.enquiries.length} of ${list.total} shown)'),
                  ),
          ),
        ),
    ];

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      itemCount: top.length + visible.length + footer.length,
      itemBuilder: (context, i) {
        if (i < top.length) return top[i];
        i -= top.length;
        if (i < visible.length) {
          final e = visible[i];
          return Padding(
            key: ValueKey(e.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: RequestCard(controller: c, enquiry: e, onOpen: () => openDetail(context, c, e.id)),
          );
        }
        return footer[i - visible.length];
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title, this.text, this.action});
  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Panel(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        Icon(icon, size: 40, color: t.colorScheme.primary),
        const SizedBox(height: 12),
        Text(title, style: t.textTheme.titleMedium, textAlign: TextAlign.center),
        if (text != null) ...[
          const SizedBox(height: 6),
          Text(text!,
              textAlign: TextAlign.center,
              style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ],
        if (action != null) ...[const SizedBox(height: 14), action!],
      ]),
    );
  }
}

class _SampleBanner extends StatelessWidget {
  const _SampleBanner();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: cs.tertiaryContainer, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(Icons.science_outlined, color: cs.onTertiaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Sample requests for testing. Changes stay on this phone and nothing is sent to your server.',
              style: TextStyle(color: cs.onTertiaryContainer),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.push});
  final PushService push;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: push.status,
      builder: (context, s, _) {
        if (s.allowed != false) return const SizedBox.shrink();
        final t = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Panel(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.notifications_off_outlined, color: t.colorScheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Notifications are off for this app, so you won’t hear about new requests until you open it.',
                    style: t.textTheme.bodyMedium,
                  ),
                ),
              ]),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: push.openSettings, child: const Text('Open settings')),
              ),
            ]),
          ),
        );
      },
    );
  }
}
