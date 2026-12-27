import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';

import 'support/fake_jobs.dart' show FakeApi, job;

import '../../../packages/zangar_app_lock/test/support/fakes.dart';

class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

IdentitySession _session(InMemoryStore store, IdentityApp app) => IdentitySession(
      config: IdentityConfig.forApp(app, issuer: 'https://idp.test/realms/zangar-dev'),
      store: store,
      browser: _Browser(),
      httpClient: MockClient((r) async => http.Response('{}', 503)),
    );

/// The same order as `main.dart`: lock first, then the app, and the session is restored only after unlocking.
void main() {
  testWidgets('a stored session stays covered until the fingerprint, then the app opens', (t) async {
    final store = InMemoryStore();
    final session = _session(store, IdentityApp.pro);
    final bio = FakeBiometrics()..result = BiometricResult.cancelled;
    final lock = AppLock(session: session, store: store, biometrics: bio);
    await t.runAsync(() async {
      await seedSession(store);
      await seedAppLock(store);
      await lock.start();
    });
    final auth = ProAuth(session: session);
    await t.pumpWidget(ProApp(auth: auth, api: FakeApi([job(JobStatus.accepted)]), lock: lock));
    unawaited(lock.whenUnlocked().then((_) => auth.bootstrap()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('app-lock')), findsOneWidget);
    expect(auth.phase.name, 'restoring', reason: 'the session is not used while locked');

    bio.result = BiometricResult.success;
    await t.tap(find.byKey(const Key('app-lock-unlock')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('app-lock')), findsNothing);
    expect(auth.phase.name, 'signedIn');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 2));
  });
}
