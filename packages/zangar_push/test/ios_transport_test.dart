import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_push/src/apns_token.dart';
import 'package:zangar_push/zangar_push.dart';

void main() {
  test('the FCM token is requested only once APNs has answered', () async {
    var apnsCalls = 0;
    var fcmCalls = 0;
    final token = await tokenAfterApns(
      apnsToken: () async => ++apnsCalls < 3 ? null : 'apns',
      fcmToken: () async {
        fcmCalls++;
        return 'fcm';
      },
      delay: Duration.zero,
    );
    expect(token, 'fcm');
    expect(apnsCalls, 3);
    expect(fcmCalls, 1);
  });

  test('no APNs token means no FCM token and no error', () async {
    var apnsCalls = 0;
    final token = await tokenAfterApns(
      apnsToken: () async {
        apnsCalls++;
        return null;
      },
      fcmToken: () async => fail('must not ask FCM without an APNs token'),
      delay: Duration.zero,
    );
    expect(token, isNull);
    expect(apnsCalls, 5);
  });

  test('apns-token-not-set from FCM is treated as not available yet; other errors surface', () async {
    Future<String?> run(String code) => tokenAfterApns(
          apnsToken: () async => 'apns',
          fcmToken: () async => throw FirebaseException(plugin: 'firebase_messaging', code: code),
        );
    expect(await run('apns-token-not-set'), isNull);
    await expectLater(run('other'), throwsA(isA<FirebaseException>()));
  });

  test('initialization asks no iOS permission', () {
    final ios = pushInitializationSettings.iOS!;
    expect(ios.requestAlertPermission, isFalse);
    expect(ios.requestBadgePermission, isFalse);
    expect(ios.requestSoundPermission, isFalse);
  });

  test('a foreground notification has a banner and sound on iOS and keeps the Android channel', () {
    final d = foregroundDetails(pushChannelOrders);
    expect(d.android!.channelId, pushChannelOrders);
    expect(d.iOS!.presentBanner, isTrue);
    expect(d.iOS!.presentSound, isTrue);
    expect(d.iOS!.threadIdentifier, pushChannelOrders);
    expect(foregroundDetails('unknown').android!.channelId, pushChannelId);
  });
}
