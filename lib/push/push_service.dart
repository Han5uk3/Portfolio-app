import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/enquiries_repository.dart';
import '../firebase_options.dart';

@immutable
class PushStatus {
  const PushStatus({
    this.started = false,
    this.firebaseReady = false,
    this.allowed,
    this.registered = false,
    this.registering = false,
    this.pushConfigured,
    this.problem,
  });

  final bool started;

  // false if flutterfire configure was never run
  final bool firebaseReady;

  // null = unknown
  final bool? allowed;

  final bool registered;
  final bool registering;

  // null = unknown
  final bool? pushConfigured;

  final String? problem;

  PushStatus copyWith({
    bool? started,
    bool? firebaseReady,
    bool? allowed,
    bool? registered,
    bool? registering,
    bool? pushConfigured,
    String? Function()? problem,
  }) =>
      PushStatus(
        started: started ?? this.started,
        firebaseReady: firebaseReady ?? this.firebaseReady,
        allowed: allowed ?? this.allowed,
        registered: registered ?? this.registered,
        registering: registering ?? this.registering,
        pushConfigured: pushConfigured ?? this.pushConfigured,
        problem: problem == null ? this.problem : problem(),
      );
}

@immutable
class PushTarget {
  const PushTarget({this.enquiryId});

  // null -> just open the Requests tab (e.g. test notification)
  final String? enquiryId;
}

// FCM + local notifications. Shouldn't ever throw, problems go into [status].
class PushService {
  PushService(this._repo);

  final EnquiriesRepository _repo;
  final _local = FlutterLocalNotificationsPlugin();
  static const _settingsChannel = MethodChannel('portfolio/settings');
  static const _askedKey = 'asked_notification_permission';

  static const channel = AndroidNotificationChannel(
    'enquiries',
    'Hiring requests',
    description: 'A notification each time someone uses the Hire me form on your website.',
    importance: Importance.high,
  );

  final status = ValueNotifier(const PushStatus());

  // AppShell consumes this and sets it back to null
  final target = ValueNotifier<PushTarget?>(null);

  VoidCallback? onForegroundMessage;

  String? _token;
  bool _started = false;

  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> start() async {
    if (_started || !_android) {
      status.value = status.value.copyWith(started: true);
      return;
    }
    _started = true;

    await _guard(_startLocal);
    await _guard(_askPermissionOnce);
    await refreshPermission();

    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      status.value = status.value.copyWith(firebaseReady: true);
    } catch (e) {
      debugPrint('Push: Firebase not set up ($e)');
      status.value = status.value.copyWith(started: true);
      return;
    }

    await _guard(_startMessaging);
    status.value = status.value.copyWith(started: true);
    unawaited(register());
  }

  Future<void> _startLocal() async {
    await _local.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_notification')),
      onDidReceiveNotificationResponse: (r) => _openPayload(r.payload),
    );
    await _local
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // cold start from one of our notifications
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) _openPayload(launch!.notificationResponse?.payload);
  }

  Future<void> _askPermissionOnce() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) ?? false) return;
    await prefs.setBool(_askedKey, true);
    await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  }

  Future<void> _startMessaging() async {
    final fm = FirebaseMessaging.instance;

    // foreground: android won't show it by itself
    FirebaseMessaging.onMessage.listen((m) {
      _guard(() => _showLocal(m));
      onForegroundMessage?.call();
    });

    // background, tapped
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _openData(m.data));

    // terminated, opened from a notification
    final initial = await fm.getInitialMessage();
    if (initial != null) _openData(initial.data);

    // Old token API on purpose. The worker sends to FCM tokens, and the newer
    // register() flow gives an installation id instead (and disables tokens).
    // ignore: deprecated_member_use
    fm.onTokenRefresh.listen((t) {
      _token = t;
      register();
    });
  }

  // after coming back from system settings
  Future<void> refreshPermission() async {
    if (!_android) return;
    await _guard(() async {
      final allowed = await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.areNotificationsEnabled();
      if (allowed != null && allowed != status.value.allowed) {
        status.value = status.value.copyWith(allowed: allowed);
      }
    });
  }

  Future<void> register() async {
    if (!status.value.firebaseReady || status.value.registering) return;
    status.value = status.value.copyWith(registering: true, problem: () => null);
    try {
      // ignore: deprecated_member_use
      _token ??= await FirebaseMessaging.instance.getToken();
      final token = _token;
      if (token == null) throw const EnquiriesException('Firebase didn’t give this phone a push address yet.');
      final configured = await _repo.registerDevice(token);
      status.value = status.value.copyWith(registered: true, pushConfigured: configured, registering: false);
    } catch (e) {
      status.value = status.value.copyWith(
        registered: false,
        registering: false,
        problem: () => e is EnquiriesException ? e.message : 'Couldn’t register this phone for notifications.',
      );
    }
  }

  Future<TestPushResult> sendTest() async {
    final result = await _repo.sendTest();
    if (result.ok) status.value = status.value.copyWith(pushConfigured: true);
    return result;
  }

  Future<void> openSettings() async {
    try {
      await _settingsChannel.invokeMethod('openNotificationSettings');
    } catch (_) {}
  }

  Future<void> _showLocal(RemoteMessage m) async {
    final n = m.notification;
    if (n == null) return;
    final id = m.data['id'] as String?;
    await _local.show(
      id: (id ?? m.messageId ?? '${DateTime.now().millisecondsSinceEpoch}').hashCode & 0x7fffffff,
      title: n.title,
      body: n.body,
      payload: jsonEncode(m.data),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          tag: id,
          styleInformation: BigTextStyleInformation(n.body ?? ''),
        ),
      ),
    );
  }

  void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final data = jsonDecode(payload);
      if (data is Map) _openData(Map<String, dynamic>.from(data));
    } catch (_) {}
  }

  void _openData(Map<String, dynamic> data) {
    switch (data['type']) {
      case 'enquiry':
        final id = data['id'];
        target.value = PushTarget(enquiryId: id is String && id.isNotEmpty ? id : null);
      case 'test':
        target.value = const PushTarget();
    }
  }

  static Future<void> _guard(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      debugPrint('Push: $e');
    }
  }
}
