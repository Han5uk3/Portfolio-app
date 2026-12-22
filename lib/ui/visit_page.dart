import 'package:flutter/material.dart';

import '../data/models.dart';
import '../util/describe.dart' as d;
import 'widgets.dart';

class VisitsPage extends StatelessWidget {
  const VisitsPage({super.key, required this.visits});
  final List<Visit> visits;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(d.plural(visits.length, 'visit'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            itemCount: visits.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => VisitTile(
              visit: visits[i],
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VisitPage(visit: visits[i]))),
            ),
          ),
        ),
      ),
    );
  }
}

class VisitPage extends StatelessWidget {
  const VisitPage({super.key, required this.visit});
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final v = visit;
    final ordered = [...v.sections]..sort((a, b) => d.sectionOrder.indexOf(a).compareTo(d.sectionOrder.indexOf(b)));

    final steps = <_Step>[
      _Step(
        Icons.login,
        'Arrived ${d.dateTime(v.startedAt)}',
        v.referrer != null ? 'From ${d.sourceName(v.source)}: ${v.referrer}' : d.sourceHint(v.source),
      ),
      for (final a in v.actions)
        _Step(
          actionIcon(a.name),
          d.actionName(a.name, a.detail),
          '${d.clock(a.at)} · ${d.duration(a.at.difference(v.startedAt))} after arriving',
          accent: d.contactActions.contains(a.name),
        ),
      _Step(
        Icons.logout,
        v.duration.inSeconds < 1 ? 'Left quickly' : 'Spent ${d.duration(v.duration)} on the page',
        'Scrolled through ${v.maxScroll}% of the page · last seen ${d.clock(v.lastSeen)}',
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Visit')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              Row(children: [
                Text(d.flag(v.country), style: const TextStyle(fontSize: 40)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Someone in ${d.place(city: v.city, region: v.region, country: v.country)}',
                        style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      '${v.returning ? 'Returning visitor' : 'First-time visitor'} · ${d.dateTime(v.startedAt)}',
                      style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
                    ),
                  ]),
                ),
              ]),

              Block(
                title: 'What happened',
                child: Panel(
                  child: Column(children: [
                    for (var i = 0; i < steps.length; i++) _StepRow(step: steps[i], last: i == steps.length - 1),
                  ]),
                ),
              ),

              Block(
                title: 'Parts of the page they saw',
                hint: 'In page order.',
                child: ordered.isEmpty
                    ? const Panel(child: Text('Didn’t scroll past the first screen.'))
                    : Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final s in ordered)
                          Pill(d.sectionName(s), icon: s == 'contact' ? Icons.mail_outline : Icons.check, accent: s == 'contact'),
                      ]),
              ),

              Block(
                title: 'About this visitor',
                hint: 'Anonymous details from their browser and internet connection.',
                child: Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Column(children: [
                    _Fact('Location', d.place(city: v.city, region: v.region, country: v.country)),
                    if (v.timezone != null) _Fact('Their time zone', v.timezone!),
                    if (v.network != null) _Fact('Network or company', v.network!),
                    _Fact('Device', d.deviceSentence(v.device, v.os).replaceFirst(RegExp(r'^an? '), '').capitalize()),
                    if (v.browser != null) _Fact('Browser', v.browser!),
                    if (v.screen != null) _Fact('Screen size', v.screen!.replaceAll('x', ' × ')),
                    if (v.language != null) _Fact('Language', d.languageName(v.language)),
                    if (v.theme != null) _Fact('Theme on arrival', v.theme == 'light' ? 'Light' : 'Dark'),
                    _Fact('Came from', d.sourceName(v.source)),
                    if (v.loadMs != null && v.loadMs! > 0)
                      _Fact('Page load', '${(v.loadMs! / 1000).toStringAsFixed(1)} s (${d.speedVerdict(v.loadMs!).toLowerCase()})'),
                    _Fact('Page', d.pageName(v.path), last: true),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on String {
  // leave "iPhone" etc. alone
  String capitalize() => length < 2 || this[1].toUpperCase() == this[1] ? this : '${this[0].toUpperCase()}${substring(1)}';
}

class _Step {
  const _Step(this.icon, this.title, this.subtitle, {this.accent = false});
  final IconData icon;
  final String title;
  final String subtitle;
  final bool accent;
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.last});
  final _Step step;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: step.accent ? cs.primary.withValues(alpha: 0.16) : cs.surfaceContainerHighest,
              shape: BoxShape.circle,
            ),
            child: Icon(step.icon, size: 18, color: step.accent ? cs.primary : cs.onSurfaceVariant),
          ),
          if (!last) Expanded(child: Container(width: 1.5, color: cs.outlineVariant)),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 6, bottom: last ? 0 : 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(step.title, style: t.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600, color: step.accent ? cs.primary : null)),
              const SizedBox(height: 2),
              Text(step.subtitle, style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.last = false});
  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: t.colorScheme.outlineVariant.withValues(alpha: 0.5))),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 130, child: Text(label, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant))),
        Expanded(child: Text(value, style: t.textTheme.bodyMedium)),
      ]),
    );
  }
}
