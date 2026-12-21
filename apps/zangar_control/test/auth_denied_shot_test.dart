import 'package:flutter/painting.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_control/ui/access_denied_screen.dart';

import 'support/shot.dart';

void main() {
  testWidgets('Control access denied capture', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'ctrl-access-denied',
      AccessDeniedScreen(onHome: () {}, onSettings: () {}),
      logical: const Size(1487, 1058),
    );
  });
}
