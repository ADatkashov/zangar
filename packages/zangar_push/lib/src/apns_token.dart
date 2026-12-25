import 'package:firebase_core/firebase_core.dart';

/// iOS hands out an FCM token only after APNs has delivered its device token, which can lag behind the permission answer
/// by a few seconds. Waits briefly and returns null when it is still missing (simulator, no network, missing push
/// entitlement): the registration then stays pending and is retried on resume and on token refresh.
Future<String?> tokenAfterApns({
  required Future<String?> Function() apnsToken,
  required Future<String?> Function() fcmToken,
  int attempts = 5,
  Duration delay = const Duration(seconds: 1),
}) async {
  try {
    for (var i = 0; i < attempts; i++) {
      if (await apnsToken() != null) return await fcmToken();
      if (i + 1 < attempts) await Future<void>.delayed(delay);
    }
  } on FirebaseException catch (e) {
    if (e.code != 'apns-token-not-set') rethrow;
  }
  return null;
}
