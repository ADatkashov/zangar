import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_control/ui/ops/refund_dialog.dart';

void main() {
  test('screens of one payment share the pending attempt and its key', () {
    final first = RefundAttempt.forIntent('p1')..key = 'k';
    expect(RefundAttempt.forIntent('p1').key, 'k');
    expect(RefundAttempt.forIntent('p2').key, isNull);
    first.clear();
    expect(RefundAttempt.forIntent('p1').key, isNull);
  });
}
