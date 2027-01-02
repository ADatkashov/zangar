import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/onboarding/onboarding_flow.dart';

import 'onboarding_flow_test.dart' show app, applicationFor, option;

/// Company-profile step (127:140527): city default only when the catalogue gives one.
Future<List<Map<String, dynamic>>> _pump(WidgetTester t, List<Map<String, Object?>> cities, {Size size = const Size(800, 1600), String locale = 'ru'}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final saved = <Map<String, dynamic>>[];
  final api = OnboardingApi(
    baseUrl: 'https://onboarding.test',
    send: (build) async {
      final request = build();
      if (request is http.Request && request.method != 'GET') saved.add(jsonDecode(request.body) as Map<String, dynamic>);
      final body = request.url.path.endsWith('/setup')
          ? {
              'cities': cities,
              'sectors': const <Object>[],
              'policy': {'version': 'dev-fixture-1', 'testOnly': true},
            }
          : applicationFor(OnboardingStep.profile);
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    },
  );
  await t.pumpWidget(app(OnboardingFlow(api: api, onSignOut: () async {}, cabinet: (_) => const SizedBox()), locale: locale));
  await t.pumpAndSettle();
  return saved;
}

Future<void> _fill(WidgetTester t) async {
  for (final (key, value) in [('tradeName', 'Fixture'), ('description', 'Services'), ('address', 'Street 1'), ('phone', '+77010000000')]) {
    await t.enterText(find.byKey(ValueKey(key)), value);
  }
  await t.pump();
}

Future<void> _continue(WidgetTester t) async {
  final button = find.text('Продолжить');
  await t.ensureVisible(button);
  await t.tap(button);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the only catalogue city is preselected and sent; counter and WhatsApp label follow V3.1 127:140527', (t) async {
    final saved = await _pump(t, [option]);
    expect(find.text('Алматы'), findsOneWidget);
    expect(find.text('WhatsApp (необязательно)'), findsOneWidget);
    expect(find.text('0/300'), findsOneWidget);
    await _fill(t);
    expect(find.text('8/300'), findsOneWidget);
    await _continue(t);
    expect(saved.single['city'], 'almaty');
    expect(saved.single['whatsapp'], isNull);
  });

  testWidgets('with several cities nothing is preselected and the step is not saved without one', (t) async {
    final saved = await _pump(t, [option, {...option, 'slug': 'astana', 'nameRu': 'Астана'}]);
    expect(find.text('Выберите город'), findsOneWidget);
    await _fill(t);
    await _continue(t);
    expect(saved, isEmpty);
    expect(find.text('Выберите город'), findsOneWidget);
  });

  testWidgets('a city chosen in the sheet is sent', (t) async {
    final saved = await _pump(t, [option, {...option, 'slug': 'astana', 'nameRu': 'Астана'}]);
    await _fill(t);
    await t.tap(find.byKey(const Key('pick-city')));
    await t.pumpAndSettle();
    await t.tap(find.text('Астана'));
    await t.pumpAndSettle();
    await _continue(t);
    expect(saved.single['city'], 'astana');
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('lays out at 320 dp with 200% text in $lang', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(t, [option], size: const Size(320, 4000), locale: lang);
      expect(find.byKey(const Key('logo-add')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
