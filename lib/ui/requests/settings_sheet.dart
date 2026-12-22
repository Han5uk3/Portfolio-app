import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../data/enquiries_controller.dart';
import '../../data/enquiries_repository.dart';
import '../../push/push_service.dart';

Future<void> showRequestsSettings(BuildContext context,
    {required EnquiriesController controller, required PushService push}) {
  push.refreshPermission();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _SettingsSheet(controller: controller, push: push),
  );
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.controller, required this.push});
  final EnquiriesController controller;
  final PushService push;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  bool _testing = false;
  TestPushResult? _result;

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _result = null;
    });
    final r = await widget.push.sendTest();
    if (mounted) {
      setState(() {
        _testing = false;
        _result = r;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: ValueListenableBuilder(
          valueListenable: widget.push.status,
          builder: (context, s, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Notifications', style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              'You get a notification each time someone sends the Hire me form.',
              style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            _Check(
              ok: s.allowed,
              title: switch (s.allowed) {
                true => 'This phone allows notifications from the app',
                false => 'Notifications are turned off for this app',
                null => 'Checking whether notifications are allowed…',
              },
              action: s.allowed == false
                  ? TextButton(onPressed: widget.push.openSettings, child: const Text('Open settings'))
                  : null,
            ),
            _Check(
              ok: !s.started ? null : (s.firebaseReady && s.registered),
              title: !s.started
                  ? 'Setting up…'
                  : !s.firebaseReady
                      ? 'Push isn’t set up in this version of the app yet'
                      : s.registering
                          ? 'Registering this phone…'
                          : s.registered
                              ? 'This phone is registered for notifications'
                              : 'This phone isn’t registered yet',
              detail: s.problem,
              action: s.firebaseReady && !s.registered && !s.registering
                  ? TextButton(onPressed: widget.push.register, child: const Text('Try again'))
                  : null,
            ),
            _Check(
              ok: s.pushConfigured,
              title: switch (s.pushConfigured) {
                true => 'Your server can send notifications',
                false => 'Your server can’t send notifications yet',
                null => 'Not sure yet whether your server can send notifications',
              },
              detail: s.pushConfigured == false ? 'It needs its Firebase key. Once that’s added, this turns green.' : null,
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: _testing ? null : _test,
              icon: _testing
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.notifications_active_outlined),
              label: Text(_testing ? 'Sending…' : 'Send a test notification'),
            ),
            if (_result != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _result!.message,
                  style: t.textTheme.bodyMedium?.copyWith(
                    color: _result!.ok ? const Color(0xFF3DDC84) : t.colorScheme.error,
                  ),
                ),
              ),
            const Divider(height: 32),
            OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse(Config.siteUrl), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Open my website'),
            ),
            if (kDebugMode) ..._debug(t),
          ]),
        ),
      ),
    );
  }

  // debug only
  List<Widget> _debug(ThemeData t) {
    final c = widget.controller;
    return [
      const Divider(height: 32),
      Text('For testing (debug builds only)', style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 8),
      if (!c.sampleMode)
        OutlinedButton.icon(
          onPressed: () {
            c.loadSamples();
            Navigator.pop(context);
          },
          icon: const Icon(Icons.science_outlined, size: 18),
          label: const Text('Load sample requests'),
        )
      else
        OutlinedButton.icon(
          onPressed: () {
            c.leaveSamples();
            Navigator.pop(context);
          },
          icon: const Icon(Icons.undo, size: 18),
          label: const Text('Back to my real requests'),
        ),
      const SizedBox(height: 4),
      Text(
        'Sample requests stay in memory on this phone. Nothing is sent to your server.',
        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
      ),
    ];
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.ok, required this.title, this.detail, this.action});
  final bool? ok;
  final String title;
  final String? detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final (icon, color) = switch (ok) {
      true => (Icons.check_circle, const Color(0xFF3DDC84)),
      false => (Icons.error_outline, const Color(0xFFFFB74D)),
      null => (Icons.help_outline, t.colorScheme.onSurfaceVariant),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 22, semanticLabel: ok == true ? 'Yes' : ok == false ? 'No' : 'Unknown'),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: t.textTheme.bodyLarge),
            if (detail != null)
              Text(detail!, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            if (action != null) Align(alignment: Alignment.centerLeft, child: action!),
          ]),
        ),
      ]),
    );
  }
}
