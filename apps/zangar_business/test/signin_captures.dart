import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_business/auth/biz_auth.dart';
import 'package:zangar_business/onboarding/onboarding_flow.dart';
import 'package:zangar_business/ui/sign_in_screen.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/shell/app_settings.dart';

import 'support/shot.dart';

class _CaptureSession implements IdentitySession {
  @override
  Stream<IdentityEvent> get events => const Stream.empty();

  @override
  Future<NativePhoneChallenge> requestPhoneCode(String value) async => NativePhoneChallenge(
    txn: 'capture transaction',
    codeLength: 6,
    resendAfter: const Duration(seconds: 60),
    expiresIn: const Duration(seconds: 120),
    cooldown: false,
    pkce: PkceSession(),
    sentAt: DateTime.now(),
  );

  @override
  Future<void> verifyPhoneCode(NativePhoneChallenge challenge, String value) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OnboardingApi _onboardingApi(Map<String, Object?> application) => OnboardingApi(
  baseUrl: 'https://onboarding.test',
  send: (build) async {
    final url = build().url.path;
    final body = url.endsWith('/setup')
        ? {
            'cities': [
              {'slug': 'almaty', 'nameRu': 'Алматы', 'nameKk': 'Алматы', 'nameEn': 'Almaty'},
            ],
            'sectors': [
              {'slug': 'home-services', 'nameRu': 'Домашние услуги', 'nameKk': 'Тұрмыстық қызметтер', 'nameEn': 'Home services'},
            ],
            'policy': {'version': 'v1', 'termsUrl': 'https://example.com/terms', 'privacyUrl': 'https://example.com/privacy'},
          }
        : application;
    return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
  },
);

Map<String, Object?> _applicationFor(OnboardingStep step) => {
  'id': 'fixture',
  'status': switch (step) {
    OnboardingStep.pending => 'UNDER_REVIEW',
    OnboardingStep.rejected => 'REJECTED',
    OnboardingStep.active => 'ACTIVE',
    _ => 'DRAFT',
  },
  if (step.index > OnboardingStep.representative.index)
    'representative': {'firstName': 'Dev', 'lastName': 'Applicant', 'policyVersion': 'v1'},
  if (step.index > OnboardingStep.company.index)
    'company': {
      'legalForm': 'LLP',
      'registrationNumber': '230640123456',
      'officialName': 'ТОО «Мастер Сервис Алматы»',
      'sector': 'home-services',
    },
  if (step.index > OnboardingStep.profile.index)
    'profile': {
      'tradeName': 'Мастер Сервис Алматы',
      'city': 'almaty',
      'address': 'ул. Сатпаева, 90',
      'description': 'Бытовые услуги для дома и офиса: сантехника, электрика, ремонт и другие работы.',
      'phone': '+7 700 123 45 67',
      'whatsapp': '+7 700 123 45 67',
    },
  if (step == OnboardingStep.rejected) ...{
    'rejectionReason': 'Некорректные или неполные данные о компании.',
    'corrections': [
      'Укажите актуальный адрес компании.',
      'Добавьте описание услуг (не менее 20 символов).',
      'Загрузите логотип компании (по желанию).',
    ],
  },
  'submittedAt': '2026-12-08T14:32:00Z',
};

Widget _onboarding(OnboardingStep step) =>
    OnboardingFlow(api: _onboardingApi(_applicationFor(step)), onSignOut: () async {}, cabinet: (_) => const SizedBox.shrink());

void registerSignInCaptures() {
  testWidgets('capture sign in', skip: !shotsEnabled, (t) async {
    final auth = BizAuth(session: _CaptureSession());
    addTearDown(auth.dispose);
    await captureScreen(
      t,
      'sign_in',
      SignInScreen(auth: auth, settings: AppSettings()),
      settle: (t) async {
        await t.runAsync(() async {
          await precacheImage(const AssetImage('assets/onboarding/storefront.png'), t.element(find.byType(SignInScreen)));
        });
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture otp', skip: !shotsEnabled, (t) async {
    final auth = BizAuth(session: _CaptureSession());
    addTearDown(auth.dispose);
    await captureScreen(
      t,
      'otp',
      SignInScreen(auth: auth, settings: AppSettings()),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('phone-field')), '7001234567');
        await t.pump();
        await t.tap(find.byKey(const Key('phone-submit')));
        await t.pumpAndSettle();
        await t.runAsync(() async {
          await precacheImage(const AssetImage('assets/onboarding/otp.png'), t.element(find.byType(SignInScreen)));
        });
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture onboarding representative', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_representative', _onboarding(OnboardingStep.representative));
  });

  testWidgets('capture onboarding company', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'onboarding_company',
      _onboarding(OnboardingStep.company),
      settle: (t) async {
        await t.runAsync(() async {
          await precacheImage(const AssetImage('assets/onboarding/active.png'), t.element(find.byType(OnboardingFlow)));
        });
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture onboarding profile', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_profile', _onboarding(OnboardingStep.profile));
  });

  testWidgets('capture onboarding review', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'onboarding_review', _onboarding(OnboardingStep.review));
  });

  testWidgets('capture onboarding pending', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'onboarding_pending',
      _onboarding(OnboardingStep.pending),
      settle: (t) async {
        await t.runAsync(() async {
          await precacheImage(const AssetImage('assets/onboarding/pending.png'), t.element(find.byType(OnboardingFlow)));
        });
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture onboarding rejected', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'onboarding_rejected',
      _onboarding(OnboardingStep.rejected),
      settle: (t) async {
        await t.runAsync(() async {
          await precacheImage(const AssetImage('assets/onboarding/rejected.png'), t.element(find.byType(OnboardingFlow)));
        });
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture onboarding active', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'onboarding_active',
      _onboarding(OnboardingStep.active),
      settle: (t) async {
        await t.runAsync(() async {
          await precacheImage(const AssetImage('assets/onboarding/active.png'), t.element(find.byType(OnboardingFlow)));
        });
        await t.pumpAndSettle();
      },
    );
  });
}
