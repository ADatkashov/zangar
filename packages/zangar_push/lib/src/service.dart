import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'api.dart';
import 'models.dart';
import 'storage.dart';
import 'transport.dart';

enum PushStatus {
  /// No Firebase options in this build (or push switched off): the app keeps polling.
  disabled,
  /// Started, nobody signed in.
  idle,
  /// The user (or OS) refused the notification permission.
  permissionDenied,
  /// Signed in but the device is not registered yet (offline, backend error): retried on resume and token refresh.
  pending,
  /// The backend refused this account for this app (not a member / not linked): not retried until the next sign-in.
  forbidden,
  registered,
}

/// Registers the device with the backend, displays foreground notifications once per event and routes taps.
/// The service never decides who is notified: the backend does. It only carries ids (no personal data) and asks the
/// owning API for details after a tap.
class PushService {
  PushService({
    required this.app,
    required this.transport,
    required this.api,
    required this.storage,
    required this.locale,
    this.onOpen,
    this.onForeground,
    this.enabled = true,
    this.revokeTimeout = const Duration(seconds: 5),
    Future<void> Function()? afterFrame,
  }) : _afterFrame = afterFrame ?? (() => SchedulerBinding.instance.endOfFrame);

  /// Completes once the signed-in screens have been built: they must exist before a kept tap is routed.
  final Future<void> Function() _afterFrame;

  final PushApp app;
  final PushTransport transport;
  final PushApi api;
  final PushStorage storage;

  /// `ru`, `kk` or `en`: the language of the server-rendered notification text and of the Android channel names.
  final String Function() locale;

  /// A notification was tapped (background, terminated or foreground-shown): navigate to the target.
  void Function(PushMessage message)? onOpen;

  /// A message arrived in the foreground: refresh the notification feed and the unread count from the server.
  void Function(PushMessage message)? onForeground;

  /// Returns true when a foreground notification would only repeat what is already on the screen (the chat of that
  /// order). The system notification is not shown then; [onForeground] still runs.
  bool Function(PushMessage message)? suppressForeground;
  final bool enabled;
  final Duration revokeTimeout;

  final _state = ValueNotifier<PushStatus>(PushStatus.disabled);
  ValueListenable<PushStatus> get statusChanges => _state;
  PushStatus get _status => _state.value;
  set _status(PushStatus value) {
    if (!_disposed) _state.value = value;
  }
  bool _disposed = false;
  PushStatus get status => _status;

  Future<void>? _starting;
  bool _started = false;
  bool _signedIn = false;
  int _session = 0;
  bool _registering = false;
  String? _registeredToken;
  String? _registeredLocale;
  String? _channelLocale;
  PushMessage? _pendingOpen;
  final _shown = _Recent(200);
  final _opened = _Recent(200);
  final _subs = <StreamSubscription<Object?>>[];

  /// Subscribes to Firebase. Safe to call before the session is restored; it requests no permission.
  Future<void> start() {
    active = this;
    return _starting ??= _start();
  }

  Future<void> _start() async {
    if (!enabled) return;
    try {
      await _nameChannels();
      await transport.initialize();
    } on Object {
      _status = PushStatus.disabled; // bad Firebase options / missing services: the app keeps polling
      return;
    }
    _started = true;
    _status = PushStatus.idle;
    _subs
      ..add(transport.tokenRefreshes.listen((t) {
        if (_signedIn) unawaited(_register(token: t));
      }))
      ..add(transport.foreground.listen(_foreground))
      ..add(transport.opened.listen(_open));
    final launch = await transport.launchMessage();
    if (launch != null) _open(launch);
  }

  /// Call when a session exists (restored or fresh): registers only if permission is already granted.
  Future<void> signedIn() async {
    await _starting;
    if (!_started) return;
    _signedIn = true;
    final pending = _pendingOpen;
    _pendingOpen = null;
    // Registering needs the network and must not hold the screen the person asked for.
    if (pending != null) unawaited(_openKept(pending));
    await _register();
  }

  Future<void> _openKept(PushMessage message) async {
    final session = _session;
    await _afterFrame();
    if (_signedIn && session == _session) onOpen?.call(message);
  }

  /// Call when the app language may have changed: renames the Android channels and tells the backend the new language of
  /// this device. Does nothing when the language is the same.
  Future<void> languageChanged() async {
    await _starting;
    if (!_started) return;
    try {
      await _nameChannels();
    } on Object {
      // The old names stay until the next language change or restart.
    }
    if (_signedIn && _status == PushStatus.registered && locale() != _registeredLocale) await _register();
  }

  Future<void> _nameChannels() async {
    final t = transport;
    final language = locale();
    if (t is! LocalizedPushTransport || language == _channelLocale) return;
    await t.setLanguage(language);
    _channelLocale = language;
  }

  /// Only the explicit device opt-in action may show the system prompt.
  Future<void> enableOnDevice() => _register(prompt: true);

  /// The backend may now accept a registration it refused before, for example after the account joined an audience.
  Future<void> registerAgain() async {
    await _starting;
    if (!_started) return;
    _registeredToken = null;
    if (_status == PushStatus.forbidden || _status == PushStatus.registered) _status = PushStatus.pending;
    await _register();
  }

  /// Retry hook for app resume / connectivity: registers again only when the previous attempt did not complete. Also picks
  /// up a change of the phone's language.
  Future<void> resume() async {
    await languageChanged();
    if (_started && _signedIn && (_status == PushStatus.pending || _status == PushStatus.permissionDenied || _status == PushStatus.registered)) {
      await _register();
    }
  }

  /// MUST run before the tokens are cleared. Revokes the device on the backend (best effort) and always invalidates the FCM token,
  /// so an offline sign-out can never leave this phone receiving the previous account's notifications.
  Future<void> beforeSignOut() async {
    await _starting;
    if (!_started) return;
    _signedIn = false;
    _session++;
    _pendingOpen = null;
    final id = await _installationId();
    try {
      await api.revoke(app: app, installationId: id).timeout(revokeTimeout);
    } on Object {
      // Offline or backend error: the token deletion below is the guarantee.
    }
    try {
      await transport.deleteToken();
    } on Object {
      // Nothing more can be done locally.
    }
    _registeredToken = null;
    _status = PushStatus.idle;
  }

  Future<bool> loadPushEnabled() => api.pushEnabled(app);
  Future<void> setPushEnabled(bool value) => api.setPushEnabled(app, value);
  Future<bool> loadHideDetails() => api.hideDetails(app);
  Future<void> setHideDetails(bool value) => api.setHideDetails(app, value);
  Future<PushPreferences> loadPreferences() => api.preferences(app);
  Future<PushPreferences> updatePreferences({bool? push, bool? hideDetails, bool? orders, bool? reminders, bool? support}) =>
      api.updatePreferences(app, push: push, hideDetails: hideDetails, orders: orders, reminders: reminders, support: support);

  /// The service of the running app, for settings screens deep in the tree (null in builds without push).
  static PushService? active;

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _signedIn = false;
    _state.dispose();
    if (identical(active, this)) active = null;
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  Future<String> _installationId() async {
    final key = 'zangar_push_installation_${app.name}';
    final existing = await storage.read(key);
    if (existing != null && existing.length == 36) return existing;
    final fresh = newInstallationId();
    await storage.write(key, fresh);
    return fresh;
  }

  Future<void> _register({String? token, bool prompt = false}) async {
    if (!_signedIn || _registering) return;
    final session = _session;
    bool current() => _signedIn && session == _session;
    _registering = true;
    try {
      final allowed = await (prompt ? transport.requestPermission() : transport.hasPermission());
      if (!current()) return;
      if (!allowed) {
        _status = PushStatus.permissionDenied;
        return;
      }
      if (!prompt && token == null && _status == PushStatus.registered && locale() == _registeredLocale) return;
      final t = token ?? await transport.token();
      if (!current()) return;
      if (t == null || t.isEmpty) {
        _status = PushStatus.pending;
        return;
      }
      if (t == _registeredToken && _status == PushStatus.registered && locale() == _registeredLocale) return;
      try {
        await _put(t, session);
      } on PushApiException catch (e) {
        if (e.status == 409) {
          await _put(t, session); // device_changed: another account held this token a moment ago; one retry is correct
        } else {
          rethrow;
        }
      }
      if (!current()) return;
      _registeredToken = t;
      _status = PushStatus.registered;
      // The language changed while the request was on its way: send the new one after this registration ends.
      if (locale() != _registeredLocale) Timer.run(() => unawaited(_register()));
    } on PushApiException catch (e) {
      if (!current()) return;
      _status = e.status == 403 ? PushStatus.forbidden : PushStatus.pending;
    } on Object {
      if (!current()) return;
      _status = PushStatus.pending; // offline: retried by resume() and the next token refresh
    } finally {
      _registering = false;
      if (_signedIn && session != _session) unawaited(_register());
    }
  }

  Future<void> _put(String token, int session) async {
    final installationId = await _installationId();
    if (!_signedIn || session != _session) return;
    final language = locale();
    await api.register(app: app, installationId: installationId, token: token, locale: language);
    if (_signedIn && session == _session) _registeredLocale = language;
  }

  void _foreground(PushMessage m) {
    if (!_signedIn || !_shown.add(m.eventId)) return;
    if (!(suppressForeground?.call(m) ?? false)) unawaited(transport.showForeground(m).catchError((Object _) {}));
    onForeground?.call(m);
  }

  void _open(PushMessage m) {
    if (!_opened.add(m.eventId)) return;
    if (!_signedIn) {
      _pendingOpen = m; // cold start: the session is still being restored
      return;
    }
    onOpen?.call(m);
  }
}

/// Bounded set of recently seen ids.
class _Recent {
  _Recent(this.capacity);
  final int capacity;
  final _ids = <String>{};
  bool add(String id) {
    if (!_ids.add(id)) return false;
    if (_ids.length > capacity) _ids.remove(_ids.first);
    return true;
  }
}
