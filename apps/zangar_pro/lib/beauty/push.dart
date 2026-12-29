import 'dart:async';

import 'package:zangar_push/zangar_push.dart';

/// One device, two backends: Home Services (this [PushApi]) and Beauty each keep their own registration of the same
/// FCM token. Home Services answers decide the outcome; Beauty only takes over when Home Services says the account is
/// not one of its specialists (403), so a Home Services specialist never waits for Beauty.
class ProPushApi extends PushApi {
  ProPushApi({required super.baseUrl, required super.send, required this.beauty, this.hasBeauty});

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
    final other = _try(() => beauty.register(app: app, installationId: installationId, token: token, locale: locale));
    try {
      await super.register(app: app, installationId: installationId, token: token, locale: locale);
    } on PushApiException catch (e) {
      if (e.status != 403 || !await other) rethrow;
    }
  }

  @override
  Future<void> revoke({required PushApp app, required String installationId}) async {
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
