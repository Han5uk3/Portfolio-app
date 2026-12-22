import 'package:flutter/material.dart';

import '../data/models.dart';
import '../util/describe.dart' as d;

class Block extends StatelessWidget {
  const Block({super.key, required this.title, this.hint, required this.child, this.trailing});
  final String title;
  final String? hint;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600))),
              if (trailing != null) trailing!,
            ],
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(hint!, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.onLongPress,
    this.borderColor,
    this.color,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? borderColor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: color ?? cs.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: borderColor == null
            ? BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5))
            : BorderSide(color: borderColor!, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, onLongPress: onLongPress, child: Padding(padding: padding, child: child)),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.noteColor,
    this.icon,
    this.iconColor,
    this.onTap,
    this.selected = false,
  });
  final String label;
  final String value;
  final String? note;
  final Color? noteColor;
  final IconData? icon;
  final Color? iconColor;

  // makes it tappable (filter tiles on Requests)
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final tile = Panel(
      onTap: onTap,
      borderColor: selected ? t.colorScheme.primary : null,
      color: selected ? Color.alphaBlend(t.colorScheme.primary.withValues(alpha: 0.08), t.colorScheme.surfaceContainer) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (icon != null) ...[Icon(icon, size: 16, color: iconColor ?? t.colorScheme.primary), const SizedBox(width: 6)],
            Expanded(
              child: Text(label,
                  style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
          ]),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5)),
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note!,
                style: t.textTheme.bodySmall?.copyWith(color: noteColor ?? t.colorScheme.onSurfaceVariant),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ],
        ],
      ),
    );
    if (onTap == null) return tile;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label: $value${note == null ? '' : ', $note'}',
      excludeSemantics: true,
      child: tile,
    );
  }
}

class BarItem {
  const BarItem(this.label, this.value, {this.leading, this.sub});
  final String label;
  final int value;
  final String? leading;
  final String? sub;
}

// "LinkedIn ███████ 12 · 40%"
class BarList extends StatelessWidget {
  const BarList({super.key, required this.items, this.total, this.empty = 'Nothing yet.', this.max = 8});
  final List<BarItem> items;
  final int? total;
  final String empty;
  final int max;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (items.isEmpty) return Panel(child: Text(empty, style: TextStyle(color: t.colorScheme.onSurfaceVariant)));
    final shown = items.take(max).toList();
    final top = shown.map((e) => e.value).fold<int>(0, (a, b) => b > a ? b : a);
    final sum = total ?? items.fold<int>(0, (a, b) => a + b.value);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        children: [
          for (final item in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    if (item.leading != null) ...[Text(item.leading!, style: const TextStyle(fontSize: 18)), const SizedBox(width: 8)],
                    Expanded(
                      child: Text(item.label, style: t.textTheme.bodyLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 8),
                    Text('${item.value}', style: t.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                    SizedBox(
                      width: 48,
                      child: Text(d.percent(item.value, sum),
                          textAlign: TextAlign.right,
                          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                    ),
                  ]),
                  if (item.sub != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(item.sub!, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                    ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: top == 0 ? 0 : item.value / top,
                      minHeight: 6,
                      backgroundColor: t.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
          if (items.length > shown.length)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('+ ${items.length - shown.length} more',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ),
        ],
      ),
    );
  }
}

// tiny bar chart, didn't want a package for this
class ColumnChart extends StatelessWidget {
  const ColumnChart({
    super.key,
    required this.values,
    required this.labels,
    required this.tooltips,
    this.height = 150,
    this.highlightLast = false,
  });
  final List<int> values;
  final List<String> labels; // '' = no label under that column
  final List<String> tooltips;
  final double height;
  final bool highlightLast;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxV = values.fold<int>(0, (a, b) => b > a ? b : a);
    final gap = values.length > 20 ? 2.0 : 4.0;
    // headroom for the value label, grows with text size
    final labelRoom = MediaQuery.textScalerOf(context).scale(10) * 1.4 + 6;
    final barMax = (height - labelRoom).clamp(12.0, height);
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
      child: Column(
        children: [
          SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < values.length; i++)
                  Expanded(
                    child: Tooltip(
                      message: tooltips[i],
                      triggerMode: TooltipTriggerMode.tap,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: gap / 2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (values[i] > 0 && values.length <= 14)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text('${values[i]}', style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
                              ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.easeOutCubic,
                              height: maxV == 0 ? 3 : (values[i] / maxV * barMax).clamp(3, barMax).toDouble(),
                              decoration: BoxDecoration(
                                color: values[i] == 0
                                    ? cs.surfaceContainerHighest
                                    : (highlightLast && i == values.length - 1 ? cs.primary : cs.primary.withValues(alpha: 0.75)),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final l in labels)
                Expanded(
                  child: Text(l,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.visible,
                      softWrap: false,
                      style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.icon, this.accent = false});
  final String text;
  final IconData? icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: accent ? cs.primary.withValues(alpha: 0.14) : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: accent ? cs.primary : cs.onSurfaceVariant), const SizedBox(width: 5)],
        Text(text, style: TextStyle(fontSize: 12.5, color: accent ? cs.primary : cs.onSurface)),
      ]),
    );
  }
}

IconData actionIcon(String name) => switch (d.actionIconName(name)) {
      'mail' => Icons.mail_outline,
      'phone' => Icons.call_outlined,
      'link' => Icons.open_in_new,
      'star' => Icons.star_outline,
      'photo' => Icons.photo_outlined,
      'person' => Icons.badge_outlined,
      'form' => Icons.edit_note,
      'info' => Icons.info_outline,
      _ => Icons.touch_app_outlined,
    };

IconData deviceIcon(String? device) => switch (device) {
      'Phone' => Icons.smartphone,
      'Tablet' => Icons.tablet_mac,
      'Desktop' => Icons.computer,
      _ => Icons.devices_other,
    };

class VisitTile extends StatelessWidget {
  const VisitTile({super.key, required this.visit, this.onTap});
  final Visit visit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final v = visit;
    final contacted = v.actions.where((a) => d.contactActions.contains(a.name)).toList();
    final readTo = v.sections.isEmpty
        ? null
        : d.sectionOrder.lastWhere((s) => v.sections.contains(s), orElse: () => v.sections.last);
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d.flag(v.country), style: const TextStyle(fontSize: 26)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Someone in ${d.place(city: v.city, region: v.region, country: v.country)}',
                        style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      'On ${d.deviceSentence(v.device, v.os)}${v.browser == null ? '' : ' · ${v.browser}'} · via ${d.sourceName(v.source)}',
                      style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
                    ),
                    if (v.network != null)
                      Text('Network: ${v.network}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(d.ago(v.startedAt), style: t.textTheme.labelMedium),
                Text(d.clock(v.startedAt), style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              ]),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            Pill(v.duration.inSeconds < 1 ? 'Left quickly' : 'Stayed ${d.duration(v.duration)}', icon: Icons.schedule),
            if (readTo != null) Pill('Read to ${d.sectionName(readTo)}', icon: Icons.menu_book_outlined),
            if (!d.isHomePage(v.path)) Pill(d.pageName(v.path), icon: Icons.description_outlined, accent: v.path?.startsWith('/hire') ?? false),
            if (v.returning) const Pill('Came back', icon: Icons.replay),
            if (contacted.isNotEmpty) Pill(d.actionName(contacted.first.name), icon: Icons.mail_outline, accent: true)
            else if (v.actions.isNotEmpty) Pill(d.actionName(v.actions.first.name, v.actions.first.detail), icon: actionIcon(v.actions.first.name)),
            if (v.actions.length > 1) Pill('+${v.actions.length - 1} more'),
          ]),
        ],
      ),
    );
  }
}

class ErrorCard extends StatelessWidget {
  const ErrorCard({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        Icon(Icons.cloud_off, color: cs.onErrorContainer),
        const SizedBox(width: 12),
        Expanded(child: Text(message, style: TextStyle(color: cs.onErrorContainer))),
        if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Retry')),
      ]),
    );
  }
}

class Grid extends StatelessWidget {
  const Grid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 560 ? 3 : 2;
      const gap = 10.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final child in children) SizedBox(width: w, child: child)],
      );
    });
  }
}
