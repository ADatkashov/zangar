import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/shell/splash.dart';

import 'support/shot.dart';

/// Opt-in design captures (see test/support/shot.dart); no-ops without env vars.
void main() {
  testWidgets('capture splash', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'splash',
      const SplashScreen(),
      settle: (t) async {
        await t.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/welcome_briefcase.png'),
            t.element(find.byType(SplashScreen)),
          );
        });
        await t.pumpAndSettle();
      },
    );
  });
}
