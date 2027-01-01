import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_client/beauty/beauty_text.dart';
import 'package:zangar_client/booking/booking_transport.dart';
import 'package:zangar_client/checkout/checkout_state.dart';
import 'package:zangar_client/ui/strings.dart';

void main() {
  test('a blocked account is told why, not offered a retry', () {
    const refused = BookingApiException(403, 'account_blocked');
    expect(refusedSubmitState(refused), SubmitState.blocked);
    for (final lang in ['ru', 'kk', 'en']) {
      final s = Strings(lang);
      expect(s['accountBlocked'], isNot('accountBlocked'));
      expect(errorText(s, const BeautyException('account_blocked')), s['accountBlocked']);
    }
  });
}
