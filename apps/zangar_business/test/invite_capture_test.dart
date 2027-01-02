import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart' show Specialist;
import 'package:zangar_business/ui/invite_status_screen.dart' show InviteStatusScreen;

import 'order_fixtures.dart' show FakeApi;
import 'support/shot.dart';

void main() {
  testWidgets('capture invitation (BZ-V3-077)', skip: !shotsEnabled, (t) async {
    final pending = Specialist(id: 'sp-inv-1', name: 'Нурлан Абенов', linked: false, active: true, available: false, inviteStatus: 'expired', phone: '+77000000000');
    await captureScreen(t, 'invite_employee', InviteStatusScreen(api: FakeApi([]), specialist: pending));
  });
}
