import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_push/zangar_push.dart';

void main() {
  const actions = ['confirm', 'assign', 'accept', 'depart', 'arrive', 'start', 'complete'];
  PushMessage message(String action, {String title = 'Status', String app = 'client', String domain = 'home'}) =>
      PushMessage(eventId: 'evt', bookingId: 'order', domain: domain, app: app,
          channel: pushChannelOrders, title: title, action: action);

  test('foreground progress follows only server-reported steps', () {
    for (final (index, action) in actions.indexed) {
      final details = foregroundDetails(pushChannelOrders, 'kk', message(action));
      expect(details.android!.showProgress, isTrue);
      expect(details.android!.progress, index + 1);
      expect(details.android!.maxProgress, actions.length);
      expect(details.iOS!.threadIdentifier, pushChannelOrders);
    }
  });

  test('private, unrelated and cancelled events never expose progress', () {
    for (final event in [
      message('start', title: 'ZANGAR'),
      message('start', title: ' Zangar '),
      message('start', app: 'control'),
      message('start', domain: 'beauty'),
      message('cancel'),
      message('estimate_proposed'),
      const PushMessage(eventId: 'evt', action: 'start'),
    ]) {
      expect(foregroundDetails(event.channel, 'en', event).android!.showProgress, isFalse);
    }
  });
}
