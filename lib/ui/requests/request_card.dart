import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../data/enquiries_controller.dart';
import '../../data/enquiries_models.dart';
import '../../util/describe.dart' as d;
import '../widgets.dart';
import 'request_bits.dart';

class RequestCard extends StatelessWidget {
  const RequestCard({super.key, required this.controller, required this.enquiry, required this.onOpen});
  final EnquiriesController controller;
  final Enquiry enquiry;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final e = enquiry;
    final status = controller.status(e.status);
    final location = e.city == null && e.country == null ? null : d.place(city: e.city, country: e.country);

    final card = Panel(
      onTap: onOpen,
      onLongPress: () => showQuickActions(context, controller, e),
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (e.unread) ...[
            Container(width: 9, height: 9, decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle)),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              e.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.textTheme.titleMedium?.copyWith(fontWeight: e.unread ? FontWeight.w700 : FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: e.starred ? 'Remove star' : 'Star',
            visualDensity: VisualDensity.compact,
            icon: Icon(e.starred ? Icons.star_rounded : Icons.star_outline_rounded,
                color: e.starred ? const Color(0xFFFFC107) : cs.onSurfaceVariant),
            onPressed: () => toggleStarWithMessage(context, controller, e),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              KindChip(kind: e.kind, label: e.kindLabel),
              StatusPill(status: status),
              if (e.hasNote)
                Tooltip(
                  message: 'Has a private note',
                  child: Icon(Icons.sticky_note_2_outlined, size: 18, color: cs.onSurfaceVariant),
                ),
              Text(d.ago(e.createdAt), style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ]),
            if (location != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                if (e.country != null) ...[Text(d.flag(e.country), style: const TextStyle(fontSize: 15)), const SizedBox(width: 6)],
                Expanded(
                  child: Text(location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ),
              ]),
            ],
            if (e.message.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(e.message, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.textTheme.bodyMedium),
            ],
          ]),
        ),
      ]),
    );

    return Semantics(
      label: [
        if (e.unread) 'Unread.',
        if (e.starred) 'Starred.',
        '${e.name}, ${e.kindLabel}, ${status.label}, ${d.ago(e.createdAt)}.',
        if (location != null) 'From $location.',
        if (e.hasNote) 'Has a private note.',
      ].join(' '),
      hint: 'Double tap to open. Long press for status and more.',
      customSemanticsActions: {
        CustomSemanticsAction(label: e.starred ? 'Remove star' : 'Star'): () => toggleStarWithMessage(context, controller, e),
        if (!e.archived) const CustomSemanticsAction(label: 'Archive'): () => archiveWithUndo(context, controller, e),
        const CustomSemanticsAction(label: 'Change status'): () => showQuickActions(context, controller, e),
      },
      child: Dismissible(
        key: ValueKey('dismiss-${e.id}'),
        direction: e.archived ? DismissDirection.endToStart : DismissDirection.horizontal,
        background: _SwipeBackground(
          alignment: Alignment.centerLeft,
          color: EnquiryStatus.archived.color(t.brightness),
          icon: Icons.archive_outlined,
          label: 'Archive',
        ),
        secondaryBackground: _SwipeBackground(
          alignment: Alignment.centerRight,
          color: const Color(0xFFFFC107),
          icon: e.starred ? Icons.star_outline_rounded : Icons.star_rounded,
          label: e.starred ? 'Remove star' : 'Star',
        ),
        // card springs back; if it no longer matches the filters the list drops it
        confirmDismiss: (dir) async {
          if (dir == DismissDirection.startToEnd) {
            await archiveWithUndo(context, controller, e);
          } else {
            await toggleStarWithMessage(context, controller, e);
          }
          return false;
        },
        child: card,
      ),
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({required this.alignment, required this.color, required this.icon, required this.label});
  final Alignment alignment;
  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(18)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
