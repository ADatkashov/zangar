import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/shell/control_backends.dart';

import 'support/admin_fakes.dart';
import 'support/shot.dart';
import 'support/trust_fake.dart';
import 'support/verification_fake.dart';

const _perms = {...trustPerms, 'VERIFICATION_READ', 'VERIFICATION_MANAGE'};

Widget _app(FakeVerification api, Set<String> perms, void Function(Future<void> Function()) onLoad) {
  final access = trustAccess(perms);
  onLoad(access.load);
  final shell = trustShell(access, FakeTrust()) as ControlBackends;
  return AccessScope(
    access: access,
    child: ControlBackends(trust: shell.trust, verification: api, child: shell.child),
  );
}

Future<void> _open(WidgetTester t, FakeVerification api, {Set<String> perms = _perms, List<String> steps = const []}) async {
  late Future<void> Function() load;
  t.view.physicalSize = const Size(1440, 1800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _app(api, perms, (f) => load = f),
    ),
  );
  await load();
  await t.pumpAndSettle();
  for (final step in ['tab-trust', ...steps]) {
    await t.ensureVisible(find.byKey(Key(step)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(step)));
    await t.pumpAndSettle();
  }
}

const _detail = ['trust-tab-verification', 'verification-ver-1'];

void main() {
  testWidgets('the tab needs VERIFICATION_READ', (t) async {
    await _open(t, FakeVerification(), perms: trustPerms);
    expect(find.byKey(const Key('trust-tab-verification')), findsNothing);
  });

  testWidgets('search and filters reach the server; empty is said', (t) async {
    final api = FakeVerification()..empty = true;
    await _open(t, api, steps: ['trust-tab-verification']);
    expect(find.byKey(const Key('paged-empty')), findsOneWidget);
    await t.enterText(find.byKey(const Key('verification-search')), 'aidar');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(api.calls.last, 'queue null null null aidar');
  });

  testWidgets('a failed load offers retry', (t) async {
    final api = FakeVerification()..readError = const ControlApiException(500, 'boom');
    await _open(t, api, steps: ['trust-tab-verification']);
    expect(find.byKey(const Key('load-error')), findsOneWidget);
  });

  testWidgets('rejection is sent only with a reason', (t) async {
    final api = FakeVerification();
    await _open(t, api, steps: [..._detail, 'verification-reject']);
    expect(t.widget<FilledButton>(find.byKey(const Key('trust-confirm'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('trust-reason')), 'Unreadable');
    await t.pump();
    await t.tap(find.byKey(const Key('trust-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('decide REJECT 2 Unreadable'));
    expect(find.textContaining('Unreadable'), findsOneWidget);
  });

  testWidgets('approval is confirmed first, then can be revoked', (t) async {
    final api = FakeVerification();
    await _open(t, api, steps: [..._detail, 'verification-approve']);
    expect(api.calls.where((c) => c.startsWith('decide')), isEmpty);
    await t.tap(find.byKey(const Key('verification-approve-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('decide APPROVE 2 null'));
    expect(find.byKey(const Key('verification-revoke')), findsOneWidget);
  });

  testWidgets('without VERIFICATION_MANAGE nothing can be decided or opened', (t) async {
    await _open(t, FakeVerification(), perms: {...trustPerms, 'VERIFICATION_READ'}, steps: _detail);
    expect(find.byKey(const Key('verification-approve')), findsNothing);
    expect(find.byKey(const Key('verification-open-0')), findsNothing);
  });

  testWidgets('a document that cannot be served is reported', (t) async {
    await _open(t, FakeVerification(), steps: [..._detail, 'verification-open-0']);
    expect(find.text('Document storage is not enabled in this environment'), findsOneWidget);
  });

  testWidgets('a small phone at 200% text does not overflow', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    late Future<void> Function() load;
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final app = _app(FakeVerification(), _perms, (f) => load = f);
    await t.pumpWidget(MaterialApp(localizationsDelegates: GlobalMaterialLocalizations.delegates, home: app));
    await load();
    await t.pumpAndSettle();
    await go(t, 'tab-trust');
    await t.ensureVisible(find.byKey(const Key('trust-tab-verification')));
    await t.pumpAndSettle();
    await go(t, 'trust-tab-verification');
    await t.scrollUntilVisible(find.byKey(const Key('verification-ver-1')), 100, scrollable: find.byType(Scrollable).last);
    await t.tap(find.byKey(const Key('verification-ver-1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('verification-head')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  const wide = Size(1440, 900);
  const phone = Size(390, 844);
  for (final (name, size, mode, lang, steps) in [
    ('queue-wide', wide, ThemeMode.light, 'ru', ['trust-tab-verification']),
    ('queue-phone-dark', phone, ThemeMode.dark, 'ru', ['trust-tab-verification']),
    ('queue-wide-en', wide, ThemeMode.light, 'en', ['trust-tab-verification']),
    ('detail-wide', wide, ThemeMode.light, 'ru', _detail),
    ('detail-phone-kk', phone, ThemeMode.light, 'kk', _detail),
    ('reject-phone', phone, ThemeMode.light, 'ru', [..._detail, 'verification-reject']),
    ('approve-wide-dark', wide, ThemeMode.dark, 'ru', [..._detail, 'verification-approve']),
  ]) {
    testWidgets('capture verification $name', skip: !shotsEnabled, (t) async {
      late Future<void> Function() load;
      final app = _app(FakeVerification(), _perms, (f) => load = f);
      await captureScreen(
        t,
        'verification-$name',
        app,
        logical: size,
        mode: mode,
        locale: Locale(lang),
        settle: (t) async {
          await load();
          await t.pumpAndSettle();
          for (final step in ['tab-trust', ...steps]) {
            if (step.startsWith('trust-tab-')) {
              await t.ensureVisible(find.byKey(Key(step)));
              await t.pumpAndSettle();
            }
            await go(t, step);
          }
        },
      );
    });
  }
}
