import 'dart:async';

import 'package:zangar_push/zangar_push.dart';

/// One device, two backends: Home Services (this [PushApi]) and Beauty each keep their own registration of the same
/// FCM token. Home Services answers decide the outcome; Beauty only takes over when Home Services says the account is
/// not one of its specialists (403), so a Home Services specialist never waits for Beauty.
class ProPushApi extends PushApi {
  ProPushApi({
    required super.baseUrl,
    required super.send,
    required this.beauty,
    this.hasBeauty,
    this.retryDelays = const [Duration(seconds: 30), Duration(minutes: 2), Duration(minutes: 10)],
  });

  /// Waits before registering with Beauty again after it failed to answer while Home Services succeeded.
  final List<Duration> retryDelays;
  Timer? _retry;

  final PushApi beauty;

  /// Whether this account is a Beauty specialist: only then does sign-out wait for Beauty's revocation.
  bool Function()? hasBeauty;

  Future<bool> _try(Future<void> Function() action) => action().then((_) => true, onError: (Object _) => false);

  @override
  Future<void> register({
    required PushApp app,
    required String installationId,
    required String token,
    required String locale,
  }) async {
    _retry?.cancel();
    Future<void> toBeauty() => beauty.register(app: app, installationId: installationId, token: token, locale: locale);
    var outage = false;
    final generation = ++_generation;
    final other = toBeauty().then((_) => true, onError: (Object e) {
      // 403 means not a Beauty specialist and is final; anything else may pass on a later try.
      outage = !(e is PushApiException && e.status == 403);
      return false;
    });
    try {
      await super.register(app: app, installationId: installationId, token: token, locale: locale);
      // Without Home Services the caller sees the failure and retries itself.
      unawaited(other.then((_) => outage ? _retryBeauty(toBeauty, generation, 0) : null));
    } on PushApiException catch (e) {
      if (e.status != 403 || !await other) rethrow;
    }
  }

  int _generation = 0;

  void _retryBeauty(Future<void> Function() register, int generation, int attempt) {
    if (generation != _generation || attempt >= retryDelays.length) return;
    _retry = Timer(retryDelays[attempt], () async {
      if (!await _try(register)) _retryBeauty(register, generation, attempt + 1);
    });
  }

  @override
  Future<void> revoke({required PushApp app, required String installationId}) async {
    _generation++; // no retry may register the device again after sign-out
    _retry?.cancel();
    final other = _try(() => beauty.revoke(app: app, installationId: installationId));
    await super.revoke(app: app, installationId: installationId);
    if (hasBeauty?.call() ?? false) await other;
  }

  @override
  Future<PushPreferences> preferences(PushApp app) async {
    try {
      return await super.preferences(app);
    } on PushApiException catch (e) {
      if (e.status != 403) rethrow;
      return beauty.preferences(app);
    }
  }

  @override
  Future<PushPreferences> updatePreferences(
    PushApp app, {
    bool? push,
    bool? hideDetails,
    bool? orders,
    bool? reminders,
    bool? support,
  }) async {
    if (push != null) unawaited(_try(() => beauty.updatePreferences(app, push: push)));
    try {
      return await super.updatePreferences(
        app,
        push: push,
        hideDetails: hideDetails,
        orders: orders,
        reminders: reminders,
        support: support,
      );
    } on PushApiException catch (e) {
      if (e.status != 403 || push == null) rethrow;
      return beauty.updatePreferences(app, push: push);
    }
  }
}
