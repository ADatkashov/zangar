import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/onboarding/onboarding_flow.dart';
import 'package:zangar_business/onboarding/onboarding_text.dart';
import 'package:zangar_design/zangar_design.dart';

const representative = {
  'firstName': 'Dev',
  'lastName': 'Applicant',
  'policyVersion': 'dev-fixture-1',
};
const company = {
  'legalForm': 'LLP',
  'registrationNumber': '123456789012',
  'officialName': 'Fixture',
  'sector': 'home-services',
};
const profile = {
  'tradeName': 'DEV Fixture',
  'city': 'almaty',
  'address': 'Fixture address',
  'description': 'Household services',
  'phone': '+77010000000',
};
const option = {
  'slug': 'almaty',
  'nameRu': 'Алматы',
  'nameKk': 'Алматы',
  'nameEn': 'Almaty',
};

Map<String, Object?> applicationFor(OnboardingStep step) => {
  'id': 'fixture',
  'status': switch (step) {
    OnboardingStep.pending => 'UNDER_REVIEW',
    OnboardingStep.rejected => 'REJECTED',
    OnboardingStep.active => 'ACTIVE',
    _ => 'DRAFT',
  },
  if (step.index > OnboardingStep.representative.index)
    'representative': representative,
  if (step.index > OnboardingStep.company.index) 'company': company,
  if (step.index > OnboardingStep.profile.index) 'profile': profile,
  if (step == OnboardingStep.rejected) ...{
    'rejectionReason': 'Please verify the address',
    'corrections': ['Update the address'],
  },
  'submittedAt': '2026-12-10T09:20:00Z',
};

Widget app(
  Widget home, {
  String locale = 'ru',
  ThemeMode theme = ThemeMode.light,
}) => MaterialApp(
  locale: Locale(locale),
  supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: zangarLightTheme(),
  darkTheme: zangarDarkTheme(),
  themeMode: theme,
  home: home,
);

OnboardingApi apiFor(Map<String, Object?> Function() current) => OnboardingApi(
  baseUrl: 'https://onboarding.test',
  send: (build) async {
    final url = build().url.path;
    final body = url.endsWith('/setup')
        ? {
            'cities': [option],
            'sectors': [
              {...option, 'slug': 'home-services'},
            ],
            'policy': {'version': 'dev-fixture-1', 'testOnly': true},
          }
        : current();
    return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
  },
);

void main() {
  for (final step in OnboardingStep.values) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('${step.name} restores from the server in $mode', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(320, 560));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          app(
            OnboardingFlow(
              api: apiFor(() => applicationFor(step)),
              onSignOut: () async {},
              cabinet: (_) => const Text('existing cabinet'),
            ),
            theme: mode,
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(OnboardingFlow));
        expect(find.text(onboardingText(context, step.name)), findsWidgets);
        expect(find.text('existing cabinet'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a rejection shows the corrections inside the reason block', (tester) async {
    await tester.pumpWidget(
      app(OnboardingFlow(api: apiFor(() => applicationFor(OnboardingStep.rejected)), onSignOut: () async {}, cabinet: (_) => const SizedBox())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Please verify the address\n• Update the address'), findsOneWidget);
  });

  testWidgets('the first step asks before signing out', (tester) async {
    var signedOut = 0;
    await tester.pumpWidget(
      app(OnboardingFlow(api: apiFor(() => applicationFor(OnboardingStep.representative)), onSignOut: () async => signedOut++, cabinet: (_) => const SizedBox())),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(OnboardingFlow));
    final arrow = find.byTooltip(onboardingText(context, 'logout'));
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sign-out-keep')));
    await tester.pumpAndSettle();
    expect(signedOut, 0);
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sign-out-confirm')));
    await tester.pumpAndSettle();
    expect(signedOut, 1);
  });
  testWidgets(
    'status refresh opens activation confirmation, then existing cabinet',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var step = OnboardingStep.pending;
      await tester.pumpWidget(
        app(
          OnboardingFlow(
            api: apiFor(() => applicationFor(step)),
            onSignOut: () async {},
            cabinet: (_) => const Text('existing cabinet'),
          ),
          locale: 'en',
        ),
      );
      await tester.pumpAndSettle();
      step = OnboardingStep.active;
      final refresh = find.text('Refresh');
      await tester.ensureVisible(refresh);
      await tester.pumpAndSettle();
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(find.text('Your company is connected'), findsOneWidget);
      final cabinet = find.text('Open dashboard');
      await tester.ensureVisible(cabinet);
      await tester.pumpAndSettle();
      await tester.tap(cabinet);
      await tester.pumpAndSettle();
      expect(find.text('existing cabinet'), findsOneWidget);
    },
  );

  testWidgets('«Изменить» on the review step opens the step that holds the values', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      app(OnboardingFlow(api: apiFor(() => applicationFor(OnboardingStep.review)), onSignOut: () async {}, cabinet: (_) => const SizedBox())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edit-company')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Профиль компании'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tradeName')), findsOneWidget);
    // System Back goes one step back.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('officialName')), findsOneWidget);
  });

  test('changed legal version reopens the representative stage', () {
    expect(
      onboardingStep(
        applicationFor(OnboardingStep.review),
        policyVersion: 'updated',
      ),
      OnboardingStep.representative,
    );
  });
}
