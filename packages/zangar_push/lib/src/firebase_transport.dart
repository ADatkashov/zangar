import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'models.dart';
import 'transport.dart';

/// The real Firebase / Android implementation. Mock transports exist only in tests.
class FirebaseTransport implements PushTransport {
  FirebaseTransport({FlutterLocalNotificationsPlugin? local}) : _local = local ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _local;
  final _opened = StreamController<PushMessage>.broadcast();
  bool _ready = false;

  @override
  Future<void> initialize() async {
    if (_ready) return;
    if (Firebase.apps.isEmpty) {
      // Native Firebase config (google-services.json via the Google services Gradle plugin). Throws when the build has none:
      // PushService then stays disabled and the app keeps polling.
      await Firebase.initializeApp();
    }
    await _local.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_zangar')),
      onDidReceiveNotificationResponse: (r) {
        final payload = r.payload;
        if (payload == null) return;
        final data = (jsonDecode(payload) as Map<String, dynamic>);
        final m = PushMessage.fromData(data);
        if (m != null) _opened.add(m);
      },
    );
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(const AndroidNotificationChannel(pushChannelId, 'ZANGAR', importance: Importance.high));
    await android?.createNotificationChannel(const AndroidNotificationChannel(pushChannelOrders, 'Заказы / Orders', importance: Importance.high));
    await android?.createNotificationChannel(const AndroidNotificationChannel(pushChannelReminders, 'Напоминания / Reminders', importance: Importance.high));
    await android?.createNotificationChannel(const AndroidNotificationChannel(pushChannelSupport, 'Поддержка / Support', importance: Importance.high));
    _ready = true;
  }

  FirebaseMessaging get _fm => FirebaseMessaging.instance;

  // The backend sends by FCM registration token (Admin SDK `Message.setToken`). Firebase 17 deprecates the token API in favour of
  // FID registration, which is opt-in via the manifest and not enabled here; the token API stays supported until it is.

  static PushMessage? _map(RemoteMessage m) =>
      PushMessage.fromData(m.data,
          title: m.notification?.title, body: m.notification?.body, channel: m.notification?.android?.channelId);

  @override
  Future<bool> requestPermission() async {
    final s = await _fm.requestPermission();
    return s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  // ignore: deprecated_member_use
  Future<String?> token() => _fm.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenRefreshes => _fm.onTokenRefresh;

  @override
  Stream<PushMessage> get foreground => FirebaseMessaging.onMessage.map(_map).where((m) => m != null).cast<PushMessage>();

  @override
  Stream<PushMessage> get opened => StreamGroupLike.merge(
        FirebaseMessaging.onMessageOpenedApp.map(_map).where((m) => m != null).cast<PushMessage>(),
        _opened.stream,
      );

  @override
  Future<PushMessage?> launchMessage() async {
    final m = await _fm.getInitialMessage();
    return m == null ? null : _map(m);
  }

  @override
  Future<void> showForeground(PushMessage m) => _local.show(
        id: m.eventId.hashCode & 0x7fffffff,
        title: m.title ?? 'ZANGAR',
        body: m.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            pushChannelIds.contains(m.channel) ? m.channel! : pushChannelId,
            'ZANGAR',
            icon: 'ic_stat_zangar',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: jsonEncode(m.toData()),
      );

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _fm.deleteToken();
}

/// Minimal stream merge (avoids a dependency for two streams).
class StreamGroupLike {
  static Stream<T> merge<T>(Stream<T> a, Stream<T> b) {
    final c = StreamController<T>.broadcast();
    final subs = <StreamSubscription<T>>[];
    c.onListen = () {
      subs..add(a.listen(c.add, onError: c.addError))..add(b.listen(c.add, onError: c.addError));
    };
    c.onCancel = () async {
      for (final s in subs) {
        await s.cancel();
      }
      subs.clear();
    };
    return c.stream;
  }
}
