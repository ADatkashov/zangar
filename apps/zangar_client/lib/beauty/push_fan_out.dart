import 'dart:async';

import 'package:zangar_push/zangar_push.dart';

/// Registers the device with a second service besides the primary one. The primary's answer decides; a failed
/// secondary registration is retried after growing pauses until it succeeds, the device is revoked or a newer
/// registration replaces it.
class FanOutPushApi extends PushApi {
  FanOutPushApi({required super.baseUrl, required super.send, required this.secondary, this.retryDelays = defaultRetryDelays});

  final PushApi secondary;
  final List<Duration> retryDelays;

  /// The Beauty free tier may need about a minute to wake up, hence the first pause.
  static const defaultRetryDelays = [Duration(seconds: 30), Duration(minutes: 2), Duration(minutes: 10), Duration(hours: 1)];

  Timer? _retry;
  int _generation = 0;
  Future<void> _pending = Future.value();

  /// The Beauty service accepts Android devices only.
  static bool get _supported => pushPlatform == 'android';

  Future<bool> _also(Future<Object?> Function() call) async {
    if (!_supported) return true;
    try {
      await call();
      return true;
    } on Exception {
      // Never fails the primary registration.
      return false;
    }
  }

  void _cancelRetry() {
    _generation++;
    _retry?.cancel();
    _retry = null;
  }

  Future<void> _registerSecondary(Future<Object?> Function() call, int generation, int attempt) async {
    final done = await _also(call);
    if (done || generation != _generation || attempt >= retryDelays.length) return;
    _retry = Timer(retryDelays[attempt], () => unawaited(_registerSecondary(call, generation, attempt + 1)));
  }

  @override
  Future<void> register({required PushApp app, required String installationId, required String token, required String locale}) async {
    await super.register(app: app, installationId: installationId, token: token, locale: locale);
    _cancelRetry();
    // Not awaited: a tapped notification waits for this method, and a sleeping secondary service takes about a minute.
    _pending = _registerSecondary(() => secondary.register(app: app, installationId: installationId, token: token, locale: locale), _generation, 0);
    unawaited(_pending);
  }

  @override
  Future<void> revoke({required PushApp app, required String installationId}) async {
    _cancelRetry();
    // Side by side, so a slow secondary does not use up the sign-out time budget of the primary. The secondary revoke
    // follows its own registration in flight, which would otherwise win and leave the device registered.
    await Future.wait([
      super.revoke(app: app, installationId: installationId),
      _pending.then((_) => _also(() => secondary.revoke(app: app, installationId: installationId))),
    ]);
  }

  @override
  Future<PushPreferences> updatePreferences(PushApp app, {bool? push, bool? hideDetails, bool? orders, bool? reminders, bool? support}) async {
    final stored = await super.updatePreferences(app, push: push, hideDetails: hideDetails, orders: orders, reminders: reminders, support: support);
    if (push != null) await _also(() => secondary.updatePreferences(app, push: push));
    return stored;
  }
}
