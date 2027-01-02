import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'apns_token.dart';
import 'channels.dart';
import 'models.dart';
import 'transport.dart';

/// No permission prompt at initialization on iOS: it is asked by [FirebaseTransport.requestPermission] only from notification settings.
@visibleForTesting
const pushInitializationSettings = InitializationSettings(
  android: AndroidInitializationSettings('@drawable/ic_stat_zangar'),
  iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
);

/// A stage of this particular foreground event, not an ETA. Never infer
/// progress from a generic or redacted message (ADR-012).
int _stage(PushMessage? message) {
  if (message == null || message.domain != 'home' || message.app != 'client' ||
      message.channel != pushChannelOrders || (message.bookingId ?? '').isEmpty ||
      (message.title ?? '').trim().isEmpty || message.title!.trim().toUpperCase() == 'ZANGAR') {
    return 0;
  }
  return switch (message.action) {
    'confirm' => 1,
    'assign' => 2,
    'accept' => 3,
    'depart' => 4,
    'arrive' => 5,
    'start' => 6,
    'complete' => 7,
    _ => 0,
  };
}

/// How a message received in the foreground is shown. The category doubles as the iOS thread (grouping) id.
@visibleForTesting
NotificationDetails foregroundDetails(String? channel, [String language = 'ru', PushMessage? message]) {
  final step = _stage(message);
  final id = pushChannelIds.contains(channel) ? channel! : pushChannelId;
  return NotificationDetails(
    android: AndroidNotificationDetails(id, pushChannelNames(language)[id]!, icon: 'ic_stat_zangar', importance: Importance.high, priority: Priority.high,
        showProgress: step > 0, maxProgress: 7, progress: step),
    iOS: DarwinNotificationDetails(
      presentBanner: true,
      presentList: true,
      presentSound: true,
      presentBadge: false,
      threadIdentifier: id,
    ),
  );
}

/// The real Firebase (Android FCM, iOS FCM over APNs) implementation. Mock transports exist only in tests.
class FirebaseTransport implements LocalizedPushTransport {
  final Future<void> Function()? onFirebaseReady;

  FirebaseTransport({FlutterLocalNotificationsPlugin? local, this.onFirebaseReady}) : _local = local ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _local;
  final _opened = StreamController<PushMessage>.broadcast();
  bool _ready = false;
  String _language = 'ru';

  @override
  Future<void> setLanguage(String language) async {
    if (language == _language) return;
    _language = language;
    if (_ready) await _createChannels();
  }

  Future<void> _createChannels() async {
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    for (final channel in pushChannelNames(_language).entries) {
      await android?.createNotificationChannel(AndroidNotificationChannel(channel.key, channel.value, importance: Importance.high));
    }
  }

  @override
  Future<void> initialize() async {
    if (_ready) return;
    if (Firebase.apps.isEmpty) {
      // Native Firebase config (google-services.json via the Google services Gradle plugin; GoogleService-Info.plist in the
      // iOS Runner target). Throws when the build has none:
      // PushService then stays disabled and the app keeps polling.
      await Firebase.initializeApp();
    }
    final ready = onFirebaseReady;
    if (ready != null) unawaited(ready());
    await _local.initialize(
      settings: pushInitializationSettings,
      onDidReceiveNotificationResponse: (r) {
        final m = messageFromPayload(r.payload);
        if (m != null) _opened.add(m);
      },
    );
    await _createChannels();
    // iOS: FCM must not show its own foreground banner, the local notification in [showForeground] is the only one.
    // The option is persisted by the plugin, so it is stated explicitly.
    if (defaultTargetPlatform == TargetPlatform.iOS) await _fm.setForegroundNotificationPresentationOptions();
    _ready = true;
  }

  FirebaseMessaging get _fm => FirebaseMessaging.instance;

  // The backend sends by FCM registration token (Admin SDK `Message.setToken`). Firebase 17 deprecates the token API in favour of
  // FID registration, which is opt-in via the manifest and not enabled here; the token API stays supported until it is.

  static PushMessage? _map(RemoteMessage m) =>
      PushMessage.fromData(m.data,
          title: m.notification?.title, body: m.notification?.body, channel: m.notification?.android?.channelId);

  @override
  Future<bool> hasPermission() async {
    final s = await _fm.getNotificationSettings();
    return s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<bool> requestPermission() async {
    final s = await _fm.requestPermission();
    return s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> token() => defaultTargetPlatform == TargetPlatform.iOS
      // ignore: deprecated_member_use
      ? tokenAfterApns(apnsToken: _fm.getAPNSToken, fcmToken: _fm.getToken)
      // ignore: deprecated_member_use
      : _fm.getToken();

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
    if (m != null) return _map(m);
    // A tap on a notification the app showed itself, after the app was closed, is only known to the local plugin.
    final local = await _local.getNotificationAppLaunchDetails();
    return local?.didNotificationLaunchApp ?? false ? messageFromPayload(local!.notificationResponse?.payload) : null;
  }

  @override
  Future<void> showForeground(PushMessage m) => _local.show(
        id: m.eventId.hashCode & 0x7fffffff,
        title: m.title ?? 'ZANGAR',
        body: m.body,
        notificationDetails: foregroundDetails(m.channel, _language, m),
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

/// The message a local notification carries in its payload; null for anything that is not one of ours.
PushMessage? messageFromPayload(String? payload) {
  if (payload == null) return null;
  try {
    final data = jsonDecode(payload);
    return data is Map<String, dynamic> ? PushMessage.fromData(data) : null;
  } on FormatException {
    return null;
  }
}
