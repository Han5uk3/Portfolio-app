import 'package:flutter/material.dart';

import '../../data/enquiries_logic.dart';
import '../../data/enquiries_models.dart';

class RequestFilters extends StatefulWidget {
  const RequestFilters({super.key, required this.filter, required this.statuses, required this.onChanged});
  final EnquiryFilter filter;
  final List<EnquiryStatus> statuses;
  final ValueChanged<EnquiryFilter> onChanged;

  @override
  State<RequestFilters> createState() => _RequestFiltersState();
}

class _RequestFiltersState extends State<RequestFilters> {
  late final _search = TextEditingController(text: widget.filter.query);

  @override
  void didUpdateWidget(RequestFilters old) {
    super.didUpdateWidget(old);
    // clear filters empties the box too
    if (widget.filter.query != _search.text) _search.text = widget.filter.query;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final f = widget.filter;
    void set(EnquiryFilter next) => widget.onChanged(next);

    Widget row(List<Widget> chips) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final c in chips) Padding(padding: const EdgeInsets.only(right: 8), child: c),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(
        controller: _search,
        onChanged: (q) => set(f.copyWith(query: q)),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search names, emails, messages and notes',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: f.query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () => set(f.copyWith(query: '')),
                ),
          filled: true,
          fillColor: t.colorScheme.surfaceContainer,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        ),
      ),
      const SizedBox(height: 10),
      row([
        FilterChip(
          label: const Text('All'),
          tooltip: 'Everything except archived',
          selected: f.statuses.isEmpty,
          showCheckmark: false,
          onSelected: (_) => set(f.copyWith(statuses: const {})),
        ),
        for (final s in widget.statuses)
          FilterChip(
            avatar: CircleAvatar(radius: 5, backgroundColor: s.color(t.brightness)),
            label: Text(s.label),
            selected: f.statuses.contains(s.id),
            showCheckmark: false,
            onSelected: (on) {
              final next = {...f.statuses};
              on ? next.add(s.id) : next.remove(s.id);
              set(f.copyWith(statuses: next));
            },
          ),
      ]),
      const SizedBox(height: 6),
      row([
        ChoiceChip(
          label: const Text('Any type'),
          selected: f.kind == null,
          showCheckmark: false,
          onSelected: (_) => set(f.copyWith(kind: () => null)),
        ),
        for (final k in EnquiryKind.values)
          ChoiceChip(
            label: Text(k.label),
            selected: f.kind == k,
            showCheckmark: false,
            onSelected: (_) => set(f.copyWith(kind: () => k)),
          ),
        FilterChip(
          avatar: Icon(f.starredOnly ? Icons.star_rounded : Icons.star_outline_rounded, size: 18),
          label: const Text('Starred only'),
          selected: f.starredOnly,
          showCheckmark: false,
          onSelected: (on) => set(f.copyWith(starredOnly: on)),
        ),
      ]),
      const SizedBox(height: 2),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (f.isActive)
            TextButton.icon(
              onPressed: () => set(f.cleared()),
              icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
              label: const Text('Clear filters'),
            )
          else
            const SizedBox(width: 1),
          PopupMenuButton<EnquirySort>(
            tooltip: 'Sort order',
            initialValue: f.sort,
            onSelected: (s) => set(f.copyWith(sort: s)),
            itemBuilder: (_) => [for (final s in EnquirySort.values) PopupMenuItem(value: s, child: Text(s.label))],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.sort, size: 18, color: t.colorScheme.primary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(f.sort.label, style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary)),
                ),
              ]),
            ),
          ),
        ],
      ),
    ]);
  }
}
