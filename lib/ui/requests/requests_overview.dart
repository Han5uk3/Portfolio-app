import 'package:flutter/material.dart';

import '../../data/enquiries_logic.dart';
import '../../data/enquiries_models.dart';
import '../../util/describe.dart' as d;
import '../widgets.dart';
import 'request_bits.dart';

class RequestsOverview extends StatelessWidget {
  const RequestsOverview({super.key, required this.list, required this.filter, required this.onFilter});
  final EnquiryList list;
  final EnquiryFilter filter;
  final ValueChanged<EnquiryFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final groups = groupCounts(list.byStatus);
    final selected = filter.group;

    Widget tile(StatusGroup g, IconData icon, EnquiryStatus colourOf, String note) => StatTile(
          label: g.label,
          value: '${groups[g]}',
          note: note,
          icon: icon,
          iconColor: colourOf.color(t.brightness),
          selected: selected == g,
          onTap: () => onFilter(filter.copyWith(statuses: selected == g ? const {} : g.statuses)),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(summarySentence(groups), style: t.textTheme.titleMedium?.copyWith(height: 1.35)),
      const SizedBox(height: 14),
      Grid(children: [
        tile(StatusGroup.newOnes, Icons.mark_email_unread_outlined, EnquiryStatus.newOne, 'Waiting for a look'),
        tile(StatusGroup.inProgress, Icons.forum_outlined, EnquiryStatus.inDiscussion, 'Reviewing, replied or talking'),
        tile(StatusGroup.accepted, Icons.check_circle_outline, EnquiryStatus.accepted, 'You said yes'),
        tile(StatusGroup.closed, Icons.inventory_2_outlined, EnquiryStatus.archived, 'Finished with'),
      ]),
      const SizedBox(height: 6),
      Text(
        selected == null ? 'Tap a box to show only those requests.' : 'Showing ${selected.label.toLowerCase()} requests. Tap the box again to show all.',
        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
      ),
      _KindSplit(byKind: list.byKind),
      Block(
        title: 'Requests over time',
        hint: 'One bar per week, for the last 12 weeks. Tap a bar to see the number.',
        child: _weeks(list.enquiries),
      ),
    ]);
  }

  Widget _weeks(List<Enquiry> items) {
    final weeks = weeklyCounts(items.map((e) => e.createdAt), now: DateTime.now());
    final last = weeks.length - 1;
    return ColumnChart(
      height: 120,
      values: [for (final w in weeks) w.count],
      labels: [for (var i = 0; i < weeks.length; i++) i == last ? 'This week' : (i % 4 == 0 ? d.shortDate(weeks[i].start) : '')],
      tooltips: [
        for (var i = 0; i < weeks.length; i++)
          '${i == last ? 'This week' : 'Week of ${d.shortDate(weeks[i].start)}'}: ${d.plural(weeks[i].count, 'request')}',
      ],
      highlightLast: true,
    );
  }
}

class _KindSplit extends StatelessWidget {
  const _KindSplit({required this.byKind});
  final Map<String, int> byKind;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = kindSplit(byKind);
    if (s.fulltime + s.freelance == 0) return const SizedBox.shrink();
    final full = kindColor(EnquiryKind.fulltime.id, t.brightness);
    final free = kindColor(EnquiryKind.freelance.id, t.brightness);

    Widget legend(Color c, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: t.textTheme.bodyMedium)),
        ]);

    return Block(
      title: 'What they want',
      child: Semantics(
        label: 'Full-time role ${s.fulltimePct}%, freelance project ${s.freelancePct}%',
        excludeSemantics: true,
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: Row(children: [
                  if (s.fulltime > 0) Expanded(flex: s.fulltime, child: ColoredBox(color: full)),
                  if (s.fulltime > 0 && s.freelance > 0) const SizedBox(width: 2),
                  if (s.freelance > 0) Expanded(flex: s.freelance, child: ColoredBox(color: free)),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 18, runSpacing: 8, children: [
              legend(full, '${EnquiryKind.fulltime.label} · ${s.fulltimePct}%'),
              legend(free, '${EnquiryKind.freelance.label} · ${s.freelancePct}%'),
            ]),
          ]),
        ),
      ),
    );
  }
}
