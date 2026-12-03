import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'support.dart';

/// App-level behaviour on top of the REAL shared SDK (only the browser, the network and the clock are fake).
/// SDK internals (PKCE, state/nonce, rotation, single-flight) are tested in packages/zangar_identity and not repeated here.
void main() {
  test('sign-in: browser gets the SDK authorization URL for zangar-client with the exact redirect; session is stored', () async {
    final h = Harness();
    await h.controller.bootstrap();
    expect(h.controller.phase, SignInPhase.signedOut);

    await h.controller.signIn();

    expect(h.controller.phase, SignInPhase.signedIn);
    final q = h.browser.lastUrl!.queryParameters;
    expect(h.browser.lastUrl!.toString(), startsWith('$issuer/protocol/openid-connect/auth'));
    expect(q['client_id'], 'zangar-client');
    expect(q['redirect_uri'], 'zangar://callback'); // exact, no wildcard
    expect(q['code_challenge_method'], 'S256');
    expect(h.browser.lastScheme, 'zangar');
    expect(await h.store.read('zangar.identity.session'), isNotNull);
    expect(h.idp.tokenBodies.single.containsKey('client_secret'), isFalse); // public client
  });

  test('cold start restores the session without any network call', () async {
    final h = Harness();
    await h.controller.signIn();
    final before = h.idp.requests.length;

    h.rebuild(); // process restart: new SDK session + new controller, same Keystore
    expect(h.controller.phase, SignInPhase.restoring);
    await h.controller.bootstrap();

    expect(h.controller.phase, SignInPhase.signedIn);
    expect(h.idp.requests.length, before); // restore never talks to Identity
  });

  test('cancelled browser: "cancelled" state, no token request, retry opens exactly one new browser', () async {
    final h = Harness();
    h.browser.cancel = true;
    await h.controller.signIn();

    expect(h.controller.phase, SignInPhase.cancelled);
    expect(h.idp.tokenBodies, isEmpty);
    expect(await h.store.read('zangar.identity.session'), isNull);

    h.browser.cancel = false;
    await h.controller.signIn();
    expect(h.controller.phase, SignInPhase.signedIn);
    expect(h.browser.calls, 2);
  });

  test('identity error in the callback -> failed with the SDK reason; no session stored', () async {
    final h = Harness();
    h.browser.autoComplete = false;
    final f = h.controller.signIn();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    h.browser.pending!.complete(h.browser.callbackFor(h.browser.lastUrl!, error: 'access_denied'));
    await f;

    expect(h.controller.phase, SignInPhase.failed);
    expect(h.controller.lastError, contains('access_denied'));
    expect(await h.store.read('zangar.identity.session'), isNull);
  });

  test('two taps do not start two sign-ins (one browser, one token exchange)', () async {
    final h = Harness();
    h.browser.autoComplete = false;
    final first = h.controller.signIn();
    final second = h.controller.signIn(); // ignored
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(h.controller.phase, SignInPhase.inBrowser);
    h.browser.pending!.complete(h.browser.callbackFor(h.browser.lastUrl!));
    await Future.wait([first, second]);

    expect(h.browser.calls, 1);
    expect(h.idp.tokenBodies.length, 1);
    expect(h.controller.phase, SignInPhase.signedIn);
  });

  test('sleeping Identity: "waking" is shown after the SDK threshold, sign-in continues when it answers', () async {
    final h = Harness(policy: const ColdStartPolicy(wakingAfter: Duration(milliseconds: 50)));
    h.idp.probeGate = Completer<void>();
    final f = h.controller.signIn();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(h.controller.phase, SignInPhase.connecting);
    expect(h.controller.waking, isTrue);
    expect(h.browser.calls, 0); // the browser (and therefore the SMS page) is not opened while Identity sleeps

    h.idp.probeGate!.complete();
    await f;
    expect(h.controller.phase, SignInPhase.signedIn);
    expect(h.browser.calls, 1);
  });

  test('cancel while Identity wakes up: cancelled, browser never opened, nothing sent', () async {
    final h = Harness(policy: const ColdStartPolicy(wakingAfter: Duration(milliseconds: 50)));
    h.idp.probeGate = Completer<void>();
    final f = h.controller.signIn();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    h.controller.cancel();
    await f;

    expect(h.controller.phase, SignInPhase.cancelled);
    expect(h.controller.busy, isFalse);
    expect(h.browser.calls, 0);
    h.idp.probeGate!.complete();
  });

  test('Identity stays down for the whole bounded budget -> unavailable, stored session untouched, no browser', () async {
    final h = Harness(
      policy: const ColdStartPolicy(
        maxAttempts: 2,
        firstAttemptTimeout: Duration(milliseconds: 30),
        attemptTimeout: Duration(milliseconds: 30),
        initialBackoff: Duration(milliseconds: 5),
        totalBudget: Duration(seconds: 2),
      ),
    );
    await h.store.write('zangar.identity.session', 'keep-me');
    h.idp.probeStatus = 503;
    await h.controller.signIn();

    expect(h.controller.phase, SignInPhase.unavailable);
    expect(h.browser.calls, 0);
    expect(await h.store.read('zangar.identity.session'), 'keep-me');
  });

  test('refresh: success updates the session, a network error keeps it, a rejected refresh token expires it', () async {
    final h = Harness();
    await h.controller.signIn();

    await h.controller.refreshNow();
    expect(h.idp.refreshCount, 1);
    expect(h.controller.lastRefreshOk, isNotNull);
    expect(h.controller.phase, SignInPhase.signedIn);

    h.idp.refreshStatus = 503;
    await h.controller.refreshNow();
    expect(h.controller.refreshFailed, isTrue);
    expect(h.controller.phase, SignInPhase.signedIn);
    expect(await h.store.read('zangar.identity.session'), isNotNull);

    h.idp.refreshStatus = 400;
    await h.controller.refreshNow();
    expect(h.controller.phase, SignInPhase.sessionExpired);
    expect(await h.store.read('zangar.identity.session'), isNull);
  });

  test('logout: SDK calls the server logout endpoint, local session is wiped, a restart stays signed out', () async {
    final h = Harness();
    await h.controller.signIn();
    await h.controller.logout();

    expect(h.idp.logoutCount, 1); // the SDK call was made (that the SERVER ended the session is NOT proven by this test)
    expect(h.controller.phase, SignInPhase.signedOut);
    expect(await h.store.read('zangar.identity.session'), isNull);

    h.rebuild();
    await h.controller.bootstrap();
    expect(h.controller.phase, SignInPhase.signedOut);
  });
}
