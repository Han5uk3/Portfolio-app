import 'package:flutter/material.dart';

import '../../data/enquiries_controller.dart';
import '../../data/enquiries_models.dart';

Color kindColor(String kind, Brightness b) {
  final dark = b == Brightness.dark;
  return switch (kind) {
    'fulltime' => dark ? const Color(0xFFA9BEFF) : const Color(0xFF3048B0),
    'freelance' => dark ? const Color(0xFFFFB98A) : const Color(0xFF994700),
    _ => dark ? const Color(0xFFA3A9B3) : const Color(0xFF5A6069),
  };
}

class KindChip extends StatelessWidget {
  const KindChip({super.key, required this.kind, required this.label});
  final String kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = kindColor(kind, Theme.of(context).brightness);
    return _Tag(text: label, color: c, icon: kind == 'fulltime' ? Icons.work_outline : Icons.handshake_outlined);
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});
  final EnquiryStatus status;

  @override
  Widget build(BuildContext context) =>
      _Tag(text: status.label, color: status.color(Theme.of(context).brightness), dot: true);
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color, this.icon, this.dot = false});
  final String text;
  final Color color;
  final IconData? icon;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[
          Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
        ],
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 5)],
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color)),
        ),
      ]),
    );
  }
}

void showMessage(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: action, behavior: SnackBarBehavior.floating));
}

// with an Undo snackbar
Future<void> archiveWithUndo(BuildContext context, EnquiriesController c, Enquiry e) async {
  final previous = e.status;
  final messenger = ScaffoldMessenger.of(context);
  final error = await c.setStatus(e.id, EnquiryStatus.archived.id);
  messenger.hideCurrentSnackBar();
  if (error != null) {
    messenger.showSnackBar(SnackBar(content: Text(error), behavior: SnackBarBehavior.floating));
    return;
  }
  messenger.showSnackBar(SnackBar(
    content: Text('Archived ${e.name}’s request'),
    behavior: SnackBarBehavior.floating,
    action: SnackBarAction(
      label: 'Undo',
      onPressed: () async {
        final err = await c.setStatus(e.id, previous);
        if (err != null) messenger.showSnackBar(SnackBar(content: Text(err), behavior: SnackBarBehavior.floating));
      },
    ),
  ));
}

Future<void> toggleStarWithMessage(BuildContext context, EnquiriesController c, Enquiry e) async {
  final messenger = ScaffoldMessenger.of(context);
  final error = await c.toggleStar(e.id);
  if (error != null) messenger.showSnackBar(SnackBar(content: Text(error), behavior: SnackBarBehavior.floating));
}

Future<void> setStatusWithMessage(BuildContext context, EnquiriesController c, String id, String status) async {
  final messenger = ScaffoldMessenger.of(context);
  final error = await c.setStatus(id, status);
  if (error != null) messenger.showSnackBar(SnackBar(content: Text(error), behavior: SnackBarBehavior.floating));
}

// also the accessible way to get at the swipe actions
Future<void> showQuickActions(BuildContext context, EnquiriesController c, Enquiry e) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) {
      final t = Theme.of(sheet);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(e.name, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            ),
            ListTile(
              leading: Icon(e.starred ? Icons.star : Icons.star_outline),
              title: Text(e.starred ? 'Remove star' : 'Star'),
              onTap: () {
                Navigator.pop(sheet);
                toggleStarWithMessage(context, c, e);
              },
            ),
            if (!e.archived)
              ListTile(
                leading: const Icon(Icons.archive_outlined),
                title: const Text('Archive'),
                onTap: () {
                  Navigator.pop(sheet);
                  archiveWithUndo(context, c, e);
                },
              ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Set status', style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ),
            for (final s in c.statuses)
              ListTile(
                leading: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: s.color(t.brightness), shape: BoxShape.circle),
                ),
                title: Text(s.label),
                trailing: s.id == e.status ? Icon(Icons.check, color: t.colorScheme.primary) : null,
                selected: s.id == e.status,
                onTap: () {
                  Navigator.pop(sheet);
                  if (s.id != e.status) setStatusWithMessage(context, c, e.id, s.id);
                },
              ),
          ]),
        ),
      );
    },
  );
}
