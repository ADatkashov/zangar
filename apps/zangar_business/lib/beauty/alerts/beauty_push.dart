import 'package:zangar_push/zangar_push.dart';

/// Registers this phone with the Beauty service for salon notifications. The token, foreground display and taps stay
/// with the app's one Firebase client ([primary]); this service only tells Beauty where to send.
PushService beautyPushService({
  required PushService primary,
  required PushTransport transport,
  required PushApi api,
  required PushStorage storage,
  required String Function() locale,
}) =>
    PushService(
      app: PushApp.business,
      transport: RegistrationOnlyTransport(primary, transport),
      api: api,
      storage: storage,
      locale: locale,
    );

class RegistrationOnlyTransport implements PushTransport {
  const RegistrationOnlyTransport(this.primary, this.inner);
  final PushService primary;
  final PushTransport inner;

  /// Waits for the primary client's Firebase; it also stays the app's [PushService.active].
  @override
  Future<void> initialize() async {
    await primary.start();
    if (primary.status == PushStatus.disabled) throw StateError('push is off');
  }

  @override
  Future<bool> hasPermission() => inner.hasPermission();
  @override
  Future<bool> requestPermission() => inner.requestPermission();
  @override
  Future<String?> token() => inner.token();
  @override
  Stream<String> get tokenRefreshes => inner.tokenRefreshes;
  @override
  Stream<PushMessage> get foreground => const Stream.empty();
  @override
  Stream<PushMessage> get opened => const Stream.empty();
  @override
  Future<PushMessage?> launchMessage() async => null;
  @override
  Future<void> showForeground(PushMessage message) async {}

  /// The primary client invalidates the token at sign-out.
  @override
  Future<void> deleteToken() async {}
}
