import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/auth/control_auth.dart';
import 'package:zangar_control/auth/web_auth_browser.dart';
import 'package:zangar_control/ui/sign_in_screen.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'support/shot.dart';

void main() {
  testWidgets('Control sign in', skip: !shotsEnabled, (t) async {
    final auth = ControlAuth(
      session: IdentitySession(
        config: IdentityConfig.forApp(IdentityApp.control, issuer: 'https://issuer.test'),
        browser: WebAuthBrowser(),
        store: InMemoryStore(),
      ),
    );
    addTearDown(auth.dispose);
    await auth.bootstrap();
    await captureScreen(
      t,
      'ctrl-sign-in-light',
      SignInScreen(auth: auth, onLanguage: (_) {}),
      logical: const Size(1487, 1058),
    );
    await captureScreen(
      t,
      'ctrl-sign-in-phone',
      SignInScreen(auth: auth, onLanguage: (_) {}, nativePhoneOverride: true),
      logical: const Size(1487, 1058),
    );
  });
}
