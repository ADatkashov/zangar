import 'models.dart';

/// Everything the service needs from Firebase and the OS, behind one seam so the logic is testable without a device.
abstract interface class PushTransport {
  /// Initializes Firebase and local notifications (Android channels). Idempotent.
  Future<void> initialize();

  /// Reads the current OS authorization without showing a permission prompt.
  Future<bool> hasPermission();

  /// Android 13+ / iOS notification permission. Returns whether notifications may be shown.
  Future<bool> requestPermission();

  Future<String?> token();
  Stream<String> get tokenRefreshes;

  /// Messages received while the app is in the foreground (the system shows nothing then).
  Stream<PushMessage> get foreground;

  /// A notification tap while the app was in the background.
  Stream<PushMessage> get opened;

  /// The notification that launched the app from the terminated state, if any.
  Future<PushMessage?> launchMessage();

  Future<void> showForeground(PushMessage message);

  /// Invalidates the device token so the previous account can never be notified again, even if the revoke call was offline.
  Future<void> deleteToken();
}

/// A transport whose user-visible system strings (Android notification channel names) follow the app language. Kept separate
/// from [PushTransport] so other implementations stay valid without it.
abstract interface class LocalizedPushTransport implements PushTransport {
  /// `ru`, `kk` or `en`. Safe before and after [initialize]; channels that already exist are renamed, their ids stay.
  Future<void> setLanguage(String language);
}
