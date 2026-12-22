import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/enquiries_controller.dart';
import '../../data/enquiries_models.dart';
import '../../data/enquiries_repository.dart';
import '../../util/describe.dart' as d;
import '../../util/time_zones.dart';
import '../widgets.dart';
import 'request_bits.dart';

class RequestDetailPage extends StatefulWidget {
  const RequestDetailPage({super.key, required this.controller, required this.id});
  final EnquiriesController controller;
  final String id;

  @override
  State<RequestDetailPage> createState() => _RequestDetailPageState();
}

enum _NoteState { idle, saving, saved, failed }

class _RequestDetailPageState extends State<RequestDetailPage> {
  static const noteMax = 4000;

  EnquiriesController get c => widget.controller;

  bool _opening = true;
  String? _openError;
  final _note = TextEditingController();
  bool _noteLoaded = false;
  Timer? _noteTimer;
  _NoteState _noteState = _NoteState.idle;
  bool _suggestReplied = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    setState(() {
      _opening = true;
      _openError = null;
    });
    try {
      final e = await c.ensure(widget.id);
      if (e != null) await c.markRead(e.id);
    } on EnquiriesException catch (e) {
      _openError = e.message;
    } catch (_) {
      _openError = 'Couldn’t open this request. Try again.';
    }
    if (mounted) setState(() => _opening = false);
  }

  @override
  void dispose() {
    // still save the note if they leave mid-typing
    if (_noteTimer?.isActive ?? false) {
      _noteTimer!.cancel();
      final text = _note.text;
      final controller = c;
      final id = widget.id;
      // next frame, the tree is locked during dispose
      Future.microtask(() => controller.update(id, note: text));
    }
    _note.dispose();
    super.dispose();
  }

  /* ── Note autosave ───────────────────────────────────── */

  void _noteChanged(String _) {
    _noteTimer?.cancel();
    _noteTimer = Timer(const Duration(seconds: 1), _saveNote);
    if (_noteState != _NoteState.idle) setState(() => _noteState = _NoteState.idle);
  }

  Future<void> _saveNote() async {
    _noteTimer?.cancel();
    final text = _note.text;
    if (text == (c.byId(widget.id)?.note ?? '')) {
      setState(() => _noteState = _NoteState.saved);
      return;
    }
    setState(() => _noteState = _NoteState.saving);
    final error = await c.update(widget.id, note: text);
    if (!mounted) return;
    // a newer save might be in flight, it reports its own result
    if (_note.text != text) return;
    setState(() => _noteState = error == null ? _NoteState.saved : _NoteState.failed);
  }

  /* ── Changes ─────────────────────────────────────────── */

  Future<void> _change({String? status, bool? starred}) async {
    final error = await c.update(widget.id, status: status, starred: starred);
    if (error != null && mounted) showMessage(context, error);
    if (status != null && mounted) setState(() => _suggestReplied = false);
  }

  Future<void> _delete(Enquiry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this request?'),
        content: const Text('This can’t be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _noteTimer?.cancel();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await c.delete(e.id);
      nav.pop();
      messenger.showSnackBar(SnackBar(content: Text('Deleted ${e.name}’s request'), behavior: SnackBarBehavior.floating));
    } on EnquiriesException catch (err) {
      messenger.showSnackBar(SnackBar(content: Text(err.message), behavior: SnackBarBehavior.floating));
    }
  }

  /* ── Contact actions ─────────────────────────────────── */

  static String _digits(String phone) {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    return digits;
  }

  Uri _mailto(Enquiry e) {
    final quoted = e.message.split('\n').map((l) => '> $l').join('\n');
    final body = 'Hi ${e.firstName},\n\n\n\nOn ${d.fullDateTime(e.createdAt)}, you wrote:\n$quoted\n';
    return Uri(
      scheme: 'mailto',
      path: e.email,
      query: 'subject=${Uri.encodeComponent('Re: your enquiry on adnanyousuf.pages.dev')}'
          '&body=${Uri.encodeComponent(body)}',
    );
  }

  Future<void> _reply(Enquiry e, Uri uri, String what) async {
    bool ok;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (!ok) {
      showMessage(context, 'Couldn’t open $what on this phone.');
      return;
    }
    final s = e.status;
    if (s == EnquiryStatus.newOne.id || s == EnquiryStatus.reviewing.id) setState(() => _suggestReplied = true);
  }

  void _copy(String text, String what) {
    Clipboard.setData(ClipboardData(text: text));
    showMessage(context, 'Copied $what');
  }

  /* ── Build ───────────────────────────────────────────── */

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final e = c.byId(widget.id);
        if (e != null && !_noteLoaded) {
          _note.text = e.note;
          _noteLoaded = true;
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('Hiring request'),
            actions: [
              if (e != null)
                PopupMenuButton<String>(
                  tooltip: 'More',
                  onSelected: (v) {
                    if (v == 'delete') _delete(e);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(Icons.delete_outline),
                        title: Text('Delete'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: e == null ? _missing(context) : _content(context, e),
            ),
          ),
        );
      },
    );
  }

  Widget _missing(BuildContext context) {
    if (_opening) return const Center(child: CircularProgressIndicator());
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (_openError != null)
        ErrorCard(message: _openError!, onRetry: _open)
      else
        Panel(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Icon(Icons.search_off, size: 40, color: t.colorScheme.primary),
            const SizedBox(height: 12),
            Text('This request no longer exists.', style: t.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text('It may have been deleted.',
                style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          ]),
        ),
    ]);
  }

  Widget _content(BuildContext context, Enquiry e) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final status = c.status(e.status);
    final hasPhone = e.phone != null && _digits(e.phone!).isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SelectableText(e.name, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                KindChip(kind: e.kind, label: e.kindLabel),
                Text(d.ago(e.createdAt), style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ]),
            ]),
          ),
          IconButton(
            tooltip: e.starred ? 'Remove star' : 'Star',
            iconSize: 30,
            icon: Icon(e.starred ? Icons.star_rounded : Icons.star_outline_rounded,
                color: e.starred ? const Color(0xFFFFC107) : cs.onSurfaceVariant),
            onPressed: () => _change(starred: !e.starred),
          ),
        ]),
        const SizedBox(height: 16),
        _StatusSelector(
          current: status,
          statuses: c.statuses,
          onChanged: (s) => _change(status: s),
        ),

        Block(
          title: 'Message',
          child: Panel(
            child: SelectableText(
              e.message.isEmpty ? '(No message)' : e.message,
              style: t.textTheme.bodyLarge?.copyWith(height: 1.45),
            ),
          ),
        ),

        Block(
          title: 'Get in touch',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (e.email.isNotEmpty)
              _BigButton(
                filled: true,
                icon: Icons.reply,
                label: 'Reply by email',
                onPressed: () => _reply(e, _mailto(e), 'your email app'),
              ),
            if (hasPhone) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: _BigButton(
                    icon: Icons.chat_outlined,
                    label: 'WhatsApp',
                    onPressed: () => _reply(e, Uri.parse('https://wa.me/${_digits(e.phone!)}'), 'WhatsApp'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _BigButton(
                    icon: Icons.call_outlined,
                    label: 'Call',
                    onPressed: () => _reply(e, Uri(scheme: 'tel', path: '+${_digits(e.phone!)}'), 'the phone app'),
                  ),
                ),
              ]),
            ],
            const SizedBox(height: 10),
            Wrap(spacing: 10, runSpacing: 10, children: [
              if (e.email.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => _copy(e.email, 'email'),
                  icon: const Icon(Icons.copy, size: 18),
                  label: Text('Copy email', semanticsLabel: 'Copy email ${e.email}'),
                ),
              if (hasPhone)
                OutlinedButton.icon(
                  onPressed: () => _copy(e.phone!, 'phone number'),
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copy phone'),
                ),
            ]),
            const SizedBox(height: 8),
            Text(
              [e.email, if (e.phone != null) e.phone!].join(' · '),
              style: t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            if (_suggestReplied) ...[
              const SizedBox(height: 12),
              _SuggestReplied(
                onYes: () => _change(status: EnquiryStatus.replied.id),
                onNo: () => setState(() => _suggestReplied = false),
              ),
            ],
          ]),
        ),

        Block(
          title: 'Private note',
          hint: 'Only you see this. It saves as you type.',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: _note,
              onChanged: _noteChanged,
              minLines: 3,
              maxLines: 10,
              maxLength: noteMax,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'For example: sent intro email, waiting to hear back',
                filled: true,
                fillColor: cs.surfaceContainer,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            _noteStatus(t),
          ]),
        ),

        Block(
          title: 'Timeline',
          child: Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(children: [
              _Fact(Icons.inbox_outlined, 'Received ${d.fullDateTime(e.createdAt)}', last: e.readAt == null && e.updatedAt == null),
              if (e.readAt != null)
                _Fact(Icons.drafts_outlined, 'First opened ${d.fullDateTime(e.readAt!)}', last: e.updatedAt == null),
              if (e.updatedAt != null) _Fact(Icons.edit_outlined, 'Last updated ${d.fullDateTime(e.updatedAt!)}', last: true),
            ]),
          ),
        ),

        ..._aboutSender(t, e),
      ],
    );
  }

  Widget _noteStatus(ThemeData t) {
    final style = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    return switch (_noteState) {
      _NoteState.idle => const SizedBox.shrink(),
      _NoteState.saving => Text('Saving…', style: style),
      _NoteState.saved => Row(children: [
          Icon(Icons.check, size: 14, color: t.colorScheme.primary),
          const SizedBox(width: 4),
          Text('Saved', style: style),
        ]),
      _NoteState.failed => Row(children: [
          Flexible(child: Text('Couldn’t save your note.', style: style?.copyWith(color: t.colorScheme.error))),
          TextButton(onPressed: _saveNote, child: const Text('Try again')),
        ]),
    };
  }

  List<Widget> _aboutSender(ThemeData t, Enquiry e) {
    if (e.country == null && e.city == null) return const [];
    final there = timeThere(e.createdAt, country: e.country, city: e.city);
    final nowThere = timeThere(DateTime.now(), country: e.country, city: e.city);
    return [
      Block(
        title: 'About the sender',
        hint: 'Based on their internet connection, so it can be off by a city or two.',
        child: Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(children: [
            _Fact(
              Icons.place_outlined,
              '${d.flag(e.country)}  ${d.place(city: e.city, country: e.country)}',
              last: there == null,
            ),
            if (there != null) _Fact(Icons.schedule, 'It was ${d.fullDateTime(there)} for them when they wrote', last: nowThere == null),
            if (nowThere != null) _Fact(Icons.access_time, 'It’s ${d.clock(nowThere)} there now', last: true),
          ]),
        ),
      ),
    ];
  }
}

class _StatusSelector extends StatelessWidget {
  const _StatusSelector({required this.current, required this.statuses, required this.onChanged});
  final EnquiryStatus current;
  final List<EnquiryStatus> statuses;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    Widget dot(EnquiryStatus s) => Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(color: s.color(b), shape: BoxShape.circle),
        );
    return DropdownMenu<String>(
      key: ValueKey(current.id), // rebuild after a change/undo
      initialSelection: current.id,
      expandedInsets: EdgeInsets.zero,
      label: const Text('Status'),
      requestFocusOnTap: false,
      leadingIcon: Padding(padding: const EdgeInsets.only(left: 6), child: dot(current)),
      textStyle: TextStyle(color: current.color(b), fontWeight: FontWeight.w600),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onSelected: (id) {
        if (id != null && id != current.id) onChanged(id);
      },
      dropdownMenuEntries: [
        for (final s in statuses) DropdownMenuEntry(value: s.id, label: s.label, leadingIcon: dot(s)),
      ],
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.icon, required this.label, required this.onPressed, this.filled = false});
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    );
    final text = Text(label, textAlign: TextAlign.center);
    return filled
        ? FilledButton.icon(style: style, onPressed: onPressed, icon: Icon(icon), label: text)
        : FilledButton.tonalIcon(style: style, onPressed: onPressed, icon: Icon(icon), label: text);
  }
}

class _SuggestReplied extends StatelessWidget {
  const _SuggestReplied({required this.onYes, required this.onNo});
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final replied = EnquiryStatus.replied.color(t.brightness);
    return Panel(
      borderColor: replied.withValues(alpha: 0.6),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 4,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.mark_email_read_outlined, color: replied),
            const SizedBox(width: 10),
            Text('Mark as Replied?', style: t.textTheme.bodyLarge),
          ]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton(onPressed: onNo, child: const Text('Not now')),
            FilledButton.tonal(onPressed: onYes, child: const Text('Yes')),
          ]),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text, {this.last = false});
  final IconData icon;
  final String text;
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
        Icon(icon, size: 18, color: t.colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: t.textTheme.bodyMedium)),
      ]),
    );
  }
}
