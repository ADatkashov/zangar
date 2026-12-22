import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/ui/specialist_form.dart' show SpecialistFormScreen;

import 'order_fixtures.dart' show FakeApi;
import 'support/shot.dart';

void main() {
  testWidgets('capture invite employee (ref 68)', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'invite_employee', SpecialistFormScreen(api: FakeApi([]), invite: true), settle: (t) async {
      await t.pumpAndSettle();
    });
  });
}
