import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../util/describe.dart' as d;
import 'visit_page.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _repo = StatsRepository();
  String _range = '7d';
  Snapshot? _snap;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final range = await _repo.lastRange();
    final cached = await _repo.cached(range);
    if (!mounted) return;
    setState(() {
      _range = range;
      _snap = cached;
    });
    await _refresh();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snap = await _repo.fetch(_range);
      if (!mounted) return;
      setState(() => _snap = snap);
    } on StatsException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // use the cached copy for this range if there is one
  Future<void> _setRange(String range) async {
    if (range == _range) return;
    await _repo.saveRange(range);
    final cached = await _repo.cached(range);
    if (!mounted) return;
    setState(() {
      _range = range;
      _snap = cached;
      _error = null;
    });
    if (cached == null) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final snap = _snap;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Portfolio', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(
              _loading
                  ? 'Updating…'
                  : snap == null
                      ? 'adnanyousuf.pages.dev'
                      : 'Updated ${d.ago(snap.fetchedAt)} · ${d.clock(snap.fetchedAt)}',
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: _refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: [
                _RangePicker(value: _range, onChanged: _setRange),
                if (_error != null) ...[const SizedBox(height: 12), ErrorCard(message: _error!, onRetry: _refresh)],
                if (snap == null && _loading)
                  const Padding(padding: EdgeInsets.only(top: 120), child: Center(child: CircularProgressIndicator()))
                else if (snap == null && _error == null)
                  const SizedBox.shrink()
                else if (snap != null)
                  ..._content(context, snap.stats),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, Stats s) {
    final t = Theme.of(context);
    final rangeName = ranges[s.range] ?? s.range;
    if (s.visits == 0) {
      return [
        const SizedBox(height: 24),
        Panel(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Icon(Icons.hourglass_empty, size: 40, color: t.colorScheme.primary),
            const SizedBox(height: 12),
            Text('No visits in the last $rangeName yet', style: t.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              s.allTimeVisits == 0
                  ? 'Share adnanyousuf.pages.dev on LinkedIn or in your bio. Visits show up here after you refresh.'
                  : 'Try a longer time range. ${d.plural(s.allTimeVisits, 'visit')} recorded since ${s.firstVisitAt == null ? 'launch' : d.shortDate(s.firstVisitAt!)}.',
              textAlign: TextAlign.center,
              style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
          ]),
        ),
        _footer(context, s),
      ];
    }

    final contactCount = s.actions.where((a) => d.contactActions.contains(a.name)).fold<int>(0, (a, b) => a + b.count);
    final contactVisits = s.recent.where((v) => v.actions.any((a) => d.contactActions.contains(a.name))).length;
    final contactSeen = s.sections.where((x) => x.label == 'contact').fold<int>(0, (a, b) => a + b.visits);
    final change = _change(s.visits, s.previousVisits);

    return [
      const SizedBox(height: 16),
      Text(
        'Your portfolio had ${d.plural(s.visits, 'visit')} in the last $rangeName'
        '${s.returning > 0 ? ', ${s.returning} of them from people who came back' : ''}. '
        '${contactVisits > 0 ? '${d.plural(contactVisits, 'visitor')} tried to contact you.' : 'Nobody has contacted you through the site in this period.'}',
        style: t.textTheme.titleMedium?.copyWith(height: 1.35),
      ),
      const SizedBox(height: 16),
      Grid(children: [
        StatTile(label: 'Visits', value: '${s.visits}', note: change.$1, noteColor: change.$2, icon: Icons.visibility_outlined),
        StatTile(
          label: 'Came back',
          value: '${s.returning}',
          note: '${s.newVisits} first-time ${s.newVisits == 1 ? 'visit' : 'visits'}',
          icon: Icons.replay,
        ),
        StatTile(
          label: 'Avg. time on site',
          value: d.duration(s.avgDuration),
          note: s.previousAvgDuration.inSeconds > 0 ? 'Before: ${d.duration(s.previousAvgDuration)}' : 'Time spent looking at the page',
          icon: Icons.schedule,
        ),
        StatTile(
          label: 'Contact clicks',
          value: '$contactCount',
          note: 'Hire me form, email, WhatsApp and LinkedIn',
          icon: Icons.mail_outline,
        ),
        StatTile(
          label: 'Reached Contact',
          value: d.percent(contactSeen, s.visits),
          note: 'Scrolled down to your contact details',
          icon: Icons.vertical_align_bottom,
        ),
        StatTile(
          label: 'Left quickly',
          value: d.percent(s.quickExits, s.visits),
          note: 'Gone within 10 seconds',
          icon: Icons.exit_to_app,
        ),
      ]),

      Block(
        title: 'Visits over time',
        hint: 'Tap a bar to see the exact number.',
        child: _timeline(s),
      ),

      Block(
        title: 'Who visited',
        hint: 'Newest first. Visitors are anonymous: you see their area, device and network, never their name.',
        trailing: s.recent.length > 6
            ? TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VisitsPage(visits: s.recent))),
                child: const Text('See all'),
              )
            : null,
        child: Column(children: [
          for (final v in s.recent.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VisitTile(
                visit: v,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VisitPage(visit: v))),
              ),
            ),
        ]),
      ),

      Block(
        title: 'What visitors did',
        hint: 'Buttons and links people clicked on your site.',
        child: BarList(
          empty: 'No clicks yet in this period.',
          items: [for (final a in s.actions) BarItem(d.actionName(a.name), a.count, sub: 'by ${d.plural(a.visits, 'visitor')}')],
        ),
      ),

      if (s.actionDetails.any((a) => d.appActions.contains(a.name)))
        Block(
          title: 'Apps they looked at',
          hint: 'Apps whose details visitors read, or whose store page they opened, from your project cards.',
          child: BarList(items: _apps(s)),
        ),

      Block(
        title: 'How far they read',
        hint: 'Share of visits that reached each part of the page.',
        child: BarList(
          total: s.visits,
          max: 10,
          items: [
            for (final id in d.sectionOrder)
              BarItem(d.sectionName(id), s.sections.where((x) => x.label == id).fold<int>(0, (a, b) => a + b.visits)),
          ],
        ),
      ),

      Block(
        title: 'How they found you',
        hint: '“Direct link” means they typed the address, used a bookmark, or tapped it in a chat app like WhatsApp.',
        child: BarList(items: [for (final x in s.sources) BarItem(d.sourceName(x.label), x.visits)]),
      ),

      Block(
        title: 'Where they are',
        hint: 'Based on the visitor’s internet connection, so it can be off by a city or two.',
        child: Column(children: [
          BarList(items: [for (final x in s.countries) BarItem(d.countryName(x.label), x.visits, leading: d.flag(x.label))]),
          const SizedBox(height: 10),
          BarList(
            empty: 'No city information yet.',
            items: [
              for (final c in s.cities)
                BarItem(d.place(city: c.city, region: c.region), c.visits, leading: d.flag(c.country)),
            ],
          ),
        ]),
      ),

      Block(
        title: 'Networks and companies',
        hint: 'The internet provider or company network each visit came from. A company name can mean someone looked you up from their office.',
        child: BarList(empty: 'No network information yet.', items: [for (final x in s.networks) BarItem(x.label, x.visits)]),
      ),

      Block(
        title: 'Devices',
        hint: 'What people used to view your site.',
        child: Column(children: [
          BarList(items: [
            for (final x in s.devices)
              BarItem(x.label, x.visits, leading: switch (x.label) { 'Phone' => '📱', 'Tablet' => '📲', 'Desktop' => '💻', _ => '🖥️' }),
          ]),
          const SizedBox(height: 10),
          BarList(items: [for (final x in s.os) BarItem(x.label, x.visits)]),
          const SizedBox(height: 10),
          BarList(items: [for (final x in s.browsers) BarItem(x.label, x.visits)]),
        ]),
      ),

      Block(
        title: 'When they visit',
        hint: 'By hour of the day and day of the week, in your phone’s time zone.',
        child: Column(children: [
          _hours(s),
          const SizedBox(height: 10),
          _weekdays(s),
        ]),
      ),

      Block(
        title: 'Site speed and reading',
        hint: 'How quickly the site loaded for visitors, and how much of the page they scrolled through.',
        child: Grid(children: [
          StatTile(
            label: 'Average load time',
            value: s.avgLoadMs > 0 ? '${(s.avgLoadMs / 1000).toStringAsFixed(1)} s' : '–',
            note: d.speedVerdict(s.avgLoadMs),
            icon: Icons.speed,
          ),
          StatTile(label: 'Average scroll', value: '${s.avgScroll}%', note: 'of the page', icon: Icons.swap_vert),
        ]),
      ),

      Block(
        title: 'Other details',
        hint: 'Browser language and the theme visitors chose.',
        child: Column(children: [
          BarList(items: [for (final x in s.languages) BarItem(d.languageName(x.label), x.visits)]),
          const SizedBox(height: 10),
          BarList(items: [for (final x in s.themes) BarItem(x.label == 'light' ? 'Light theme' : 'Dark theme', x.visits)]),
        ]),
      ),

      _footer(context, s),
    ];
  }

  // details + store opens, summed per app
  List<BarItem> _apps(Stats s) {
    final details = <String, int>{};
    final store = <String, int>{};
    for (final a in s.actionDetails) {
      if (a.detail.isEmpty) continue;
      if (a.name == 'project_details') details[a.detail] = (details[a.detail] ?? 0) + a.count;
      if (a.name == 'store_link') store[a.detail] = (store[a.detail] ?? 0) + a.count;
    }
    final names = {...details.keys, ...store.keys}.toList()
      ..sort((a, b) => ((details[b] ?? 0) + (store[b] ?? 0)).compareTo((details[a] ?? 0) + (store[a] ?? 0)));
    return [
      for (final n in names)
        BarItem(n, (details[n] ?? 0) + (store[n] ?? 0),
            sub: [
              if ((details[n] ?? 0) > 0) 'Details read ${details[n]}×',
              if ((store[n] ?? 0) > 0) 'Store page opened ${store[n]}×',
            ].join(' · ')),
    ];
  }

  (String, Color?) _change(int now, int before) {
    final period = ranges[_range] ?? '';
    if (before == 0) return (now == 0 ? 'No visits before either' : 'None in the previous $period', null);
    final pct = ((now - before) * 100 / before).round();
    if (pct == 0) return ('Same as the previous $period', null);
    return (
      '${pct > 0 ? '▲' : '▼'} ${pct.abs()}% vs previous $period',
      pct > 0 ? const Color(0xFF3DDC84) : const Color(0xFFFF8A80),
    );
  }

  Widget _timeline(Stats s) {
    final now = DateTime.now();
    final starts = <DateTime>[];
    final labels = <String>[];
    final names = <String>[];
    switch (s.range) {
      case '24h':
        final first = DateTime(now.year, now.month, now.day, now.hour).subtract(const Duration(hours: 23));
        for (var i = 0; i < 24; i++) {
          final h = first.add(Duration(hours: i));
          starts.add(h);
          labels.add(i % 6 == 0 ? d.hourLabel(h.hour) : '');
          names.add('${d.hourLabel(h.hour)}–${d.hourLabel((h.hour + 1) % 24)}');
        }
      case '7d':
      case '30d':
        final days = s.range == '7d' ? 7 : 30;
        final today = DateTime(now.year, now.month, now.day);
        for (var i = days - 1; i >= 0; i--) {
          final day = DateTime(today.year, today.month, today.day - i);
          starts.add(day);
          labels.add(days == 7 ? d.weekdayNames[day.weekday - 1] : (i % 7 == 0 ? d.shortDate(day) : ''));
          names.add('${d.weekdayNames[day.weekday - 1]} ${d.shortDate(day)}');
        }
      case '90d':
        final today = DateTime(now.year, now.month, now.day);
        for (var i = 12; i >= 0; i--) {
          final w = DateTime(today.year, today.month, today.day - 6 - 7 * i);
          starts.add(w);
          labels.add(i % 4 == 0 ? d.shortDate(w) : '');
          names.add('Week of ${d.shortDate(w)}');
        }
      default:
        for (var i = 11; i >= 0; i--) {
          final m = DateTime(now.year, now.month - i, 1);
          starts.add(m);
          labels.add(i % 2 == 0 ? d.monthYear(m).substring(0, 3) : '');
          names.add(d.monthYear(m));
        }
    }
    final counts = List<int>.filled(starts.length, 0);
    for (final time in s.times) {
      final local = time.toLocal();
      for (var i = starts.length - 1; i >= 0; i--) {
        if (!local.isBefore(starts[i])) {
          counts[i]++;
          break;
        }
      }
    }
    return ColumnChart(
      values: counts,
      labels: labels,
      tooltips: [for (var i = 0; i < counts.length; i++) '${names[i]}: ${d.plural(counts[i], 'visit')}'],
      highlightLast: true,
    );
  }

  Widget _hours(Stats s) {
    final counts = List<int>.filled(24, 0);
    for (final time in s.times) {
      counts[time.toLocal().hour]++;
    }
    return ColumnChart(
      height: 110,
      values: counts,
      labels: [for (var h = 0; h < 24; h++) h % 6 == 0 ? d.hourLabel(h) : ''],
      tooltips: [for (var h = 0; h < 24; h++) '${d.hourLabel(h)}–${d.hourLabel((h + 1) % 24)}: ${d.plural(counts[h], 'visit')}'],
    );
  }

  Widget _weekdays(Stats s) {
    final counts = List<int>.filled(7, 0);
    for (final time in s.times) {
      counts[time.toLocal().weekday - 1]++;
    }
    return ColumnChart(
      height: 110,
      values: counts,
      labels: d.weekdayNames,
      tooltips: [for (var i = 0; i < 7; i++) '${d.weekdayNames[i]}: ${d.plural(counts[i], 'visit')}'],
    );
  }

  Widget _footer(BuildContext context, Stats s) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${d.plural(s.allTimeVisits, 'visit')} recorded in total'
            '${s.firstVisitAt == null ? '' : ' since ${d.shortDate(s.firstVisitAt!)} ${s.firstVisitAt!.year}'}. '
            'Visits are kept for about 13 months.',
            style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            OutlinedButton.icon(
              onPressed: () => _open(Config.siteUrl),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Open my website'),
            ),
            OutlinedButton.icon(
              onPressed: () => _open('${Config.siteUrl}/?notrack=1'),
              icon: const Icon(Icons.visibility_off_outlined, size: 18),
              label: const Text('Don’t count my visits'),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
            '“Don’t count my visits” opens your site once in this phone’s browser and tells it to stop counting you there. '
            'Do the same on any other browser you use.',
            style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Couldn’t open $url')));
    }
  }
}

class _RangePicker extends StatelessWidget {
  const _RangePicker({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final e in ranges.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(e.value),
              selected: e.key == value,
              showCheckmark: false,
              onSelected: (_) => onChanged(e.key),
            ),
          ),
      ]),
    );
  }
}
