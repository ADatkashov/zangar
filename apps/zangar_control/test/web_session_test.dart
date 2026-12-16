import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/auth/control_auth.dart';
import 'package:zangar_control/auth/web_session.dart';
import 'package:zangar_control/ui/sign_in_screen.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  final origin = Uri.parse('https://control.test/');
  test('BFF session uses same-origin CSRF, no bearer, and expires on 401', () async {
    var expired = false;
    final session =
        ControlWebSession(
            origin,
            (_) {},
            client: MockClient((request) async {
              expect(request.headers.containsKey('Authorization'), isFalse);
              if (request.url.path == '/control/session') {
                return http.Response('', 200, headers: {'X-CSRF-TOKEN': 'test-csrf'});
              }
              expect(request.headers['X-CSRF-TOKEN'], 'test-csrf');
              return http.Response('', 401);
            }),
          )
          ..onExpired = () {
            expired = true;
          };
    expect(await session.restore(), isTrue);
    await expectLater(
      session.send(() => http.Request('GET', Uri.parse('https://other.test/api/v1/control/reviews'))),
      throwsStateError,
    );
    await session.send(() => http.Request('GET', origin.resolve('/api/v1/control/reviews')));
    expect(expired, isTrue);
    await expectLater(
      session.send(() => http.Request('GET', origin.resolve('/api/v1/control/reviews'))),
      throwsStateError,
    );
  });

  test('static HTML fallback cannot restore an operator', () async {
    final session = ControlWebSession(
      origin,
      (_) {},
      client: MockClient((_) async => http.Response('<html></html>', 200)),
    );
    await expectLater(session.restore(), throwsStateError);
  });

  for (final (width, lang) in [(320.0, 'ru'), (768.0, 'kk'), (1440.0, 'en')]) {
    testWidgets('web login at $width in $lang uses the server redirect', (t) async {
      t.view.physicalSize = Size(width, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      String? target;
      final auth = ControlAuth.web(
        ControlWebSession(origin, (url) => target = url, client: MockClient((_) async => http.Response('', 401))),
      );
      addTearDown(auth.dispose);
      await auth.bootstrap();
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          darkTheme: zangarDarkTheme(),
          themeMode: width == 768 ? ThemeMode.dark : ThemeMode.light,
          locale: Locale(lang),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: SignInScreen(auth: auth, onLanguage: (_) {}),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      final login = find.byKey(const Key('sign-in'));
      await t.ensureVisible(login);
      await t.pumpAndSettle();
      await t.tap(login);
      await t.pump();
      expect(target, 'https://control.test/oauth2/authorization/control');
      expect(auth.phase, ControlAuthPhase.signingIn);
      expect(t.takeException(), isNull);
    });
  }
}
