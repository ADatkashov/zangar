import 'package:zangar_phone_signin/zangar_phone_signin.dart';
import 'package:zangar_pro/shell/profile_security_screens.dart';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/profile_help_screen.dart';
import 'package:zangar_pro/ui/sign_in_screen.dart';
import 'package:zangar_pro/ui/strings.dart';
import 'package:zangar_pro/ui/reviews_screen.dart';
import 'package:zangar_pro/ui/disputes_screen.dart';
import 'package:zangar_pro/ui/support_screen.dart';

import 'shot.dart';
import 'fake_jobs.dart' as ui show FakeApi;

import 'capture_fixtures.dart';

import '../../../../packages/zangar_app_lock/test/support/fakes.dart';

class _FakeBrowser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

void registerWorkspaceCaptures() {
  testWidgets('capture security with the biometric switch 73', skip: !shotsEnabled, (t) async {
    final store = InMemoryStore();
    final session = IdentitySession(config: IdentityConfig.forApp(IdentityApp.pro, issuer: 'https://idp.test/realms/zangar-dev'), store: store, browser: _NoBrowser());
    final lock = AppLock(session: session, store: store, biometrics: FakeBiometrics());
    await captureScreen(t, 'pro73-before', const ProfileSecurityScreen(), logical: const Size(512, 768), statusInset: 34);
    await t.runAsync(() async {
      await seedSession(store);
      await seedAppLock(store);
      await lock.start();
    });
    await captureScreen(t, 'pro73', AppLockScope(lock: lock, child: const ProfileSecurityScreen()), logical: const Size(512, 768), statusInset: 34);
  });

  testWidgets('capture review and dispute details 62 65', skip: !shotsEnabled, (
    t,
  ) async {
    final api = tripApi();
    api.reviewsData.add(
      ProReview(
        id: 'rv1',
        bookingId: 'b1',
        orderNumber: 'Z-100147',
        serviceTitle: 'Ремонт смесителя',
        rating: 5,
        comment: 'Отличная работа! Мастер приехал вовремя, быстро нашёл причину протечки и аккуратно заменил смеситель. Всё работает, никаких проблем.',
        punctual: true,
        quality: true,
        tidy: true,
        published: true,
        createdAt: DateTime(2026, 12, 11, 16, 45),
      ),
    );
    await captureScreen(
      t,
      'pro62',
      ReviewsScreen(api: api),
      logical: const Size(369, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('review-rv1')));
        await t.pumpAndSettle();
      },
    );
    api.disputesData.add(
      ProDispute(
        id: 'dp1',
        bookingId: 'b1',
        orderNumber: 'Z-100147',
        serviceTitle: 'Ремонт смесителя',
        slot: DateTime(2026, 12, 10, 9, 0),
        reason: 'quality',
        description: 'Клиент считает, что проблема не решена — смеситель всё ещё подтекает.',
        status: 'open',
        createdAt: DateTime(2026, 12, 10, 14, 26),
      ),
    );
    api.disputeMsgs['dp1'] = [
      ThreadMsg(
        id: 'd1',
        authorRole: 'control',
        body: 'Приняли спор в работу. Опишите, пожалуйста, что было сделано.',
        createdAt: DateTime(2026, 12, 10, 14, 30),
      ),
      ThreadMsg(
        id: 'd2',
        authorRole: 'pro',
        body: 'Здравствуйте. Готов приехать повторно сегодня вечером и устранить проблему.',
        createdAt: DateTime(2026, 12, 10, 14, 40),
      ),
    ];
    await captureScreen(
      t,
      'pro65',
      DisputesScreen(api: api),
      logical: const Size(369, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('dispute-dp1')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture reviews and dispute variants 61 62 65', skip: !shotsEnabled, (
    t,
  ) async {
    final api = tripApi();
    api.meData = const ProMe(
      name: 'Тестовый мастер',
      partnerName: 'Тестовая компания',
      available: true,
      ratingAvg: 4.7,
      publishedReviews: 2,
      totalReviews: 3,
      completedJobs: 214,
    );
    api.reviewsData.addAll([
      ProReview(
        id: 'rv1',
        bookingId: 'b1',
        orderNumber: 'Z-100147',
        serviceTitle: 'Ремонт смесителя',
        rating: 5,
        comment: 'Отличная работа! Мастер приехал вовремя, быстро нашёл причину протечки и аккуратно заменил смеситель.',
        punctual: true,
        quality: true,
        tidy: false,
        published: true,
        createdAt: DateTime(2026, 12, 11, 16, 45),
      ),
      ProReview(
        id: 'rv2',
        bookingId: 'b2',
        orderNumber: 'Z-100138',
        serviceTitle: 'Установка розетки',
        rating: 4,
        comment: 'Качественно установил розетку.',
        published: false,
        createdAt: DateTime(2026, 12, 8, 12, 0),
      ),
    ]);
    api.disputesData.add(
      ProDispute(
        id: 'dp1',
        bookingId: 'b1',
        orderNumber: 'Z-100147',
        serviceTitle: 'Ремонт смесителя',
        slot: DateTime(2026, 12, 10, 9, 0),
        reason: 'quality',
        description: 'Клиент считает, что проблема не решена — смеситель всё ещё подтекает.',
        status: 'open',
        createdAt: DateTime(2026, 12, 10, 14, 26),
      ),
    );
    for (final (suffix, size, mode) in [
      ('320', const Size(320, 800), ThemeMode.light),
      ('dark', const Size(369, 800), ThemeMode.dark),
    ]) {
      await captureScreen(
        t,
        'pro61_$suffix',
        ReviewsScreen(api: api),
        logical: size,
        mode: mode,
      );
      await captureScreen(
        t,
        'pro62_$suffix',
        ReviewsScreen(api: api),
        logical: size,
        mode: mode,
        settle: (t) async {
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('review-rv1')));
          await t.pumpAndSettle();
        },
      );
      await captureScreen(
        t,
        'pro65_$suffix',
        DisputesScreen(api: api),
        logical: size,
        mode: mode,
        settle: (t) async {
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('dispute-dp1')));
          await t.pumpAndSettle();
        },
      );
    }
  });

  testWidgets('capture lists', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    api.meData = const ProMe(
      name: 'Тестовый мастер',
      partnerName: 'Тестовая компания',
      available: true,
      ratingAvg: 4.7,
      publishedReviews: 3,
      totalReviews: 3,
      completedJobs: 214,
    );
    api.reviewsData.addAll([
      ProReview(
        id: 'rv61a',
        bookingId: 'b61a',
        orderNumber: 'Z-100147',
        serviceTitle: 'Ремонт смесителя',
        rating: 5,
        comment: 'Отличная работа! Быстро и аккуратно заменил смеситель. Всё работает, спасибо!',
        published: true,
        createdAt: DateTime(2026, 12, 10, 12, 0),
      ),
      ProReview(
        id: 'rv61b',
        bookingId: 'b61b',
        orderNumber: 'Z-100138',
        serviceTitle: 'Установка розетки',
        rating: 4,
        comment: 'Качественно установил розетку, всё аккуратно. Приехал вовремя, вежливый мастер.',
        published: true,
        createdAt: DateTime(2026, 12, 8, 12, 0),
      ),
      ProReview(
        id: 'rv61c',
        bookingId: 'b61c',
        orderNumber: 'Z-100132',
        serviceTitle: 'Ремонт унитаза',
        rating: 5,
        comment: 'Починил унитаз, теперь всё отлично. Рекомендую!',
        published: true,
        createdAt: DateTime(2026, 12, 6, 12, 0),
      ),
    ]);
    await captureScreen(
      t,
      'pro61',
      ReviewsScreen(api: api),
      logical: const Size(369, 800),
    );
    for (final (suffix, size, mode, scale) in [
      ('', const Size(369, 800), ThemeMode.light, 1.0),
      ('_320', const Size(320, 800), ThemeMode.light, 2.0),
      ('_dark', const Size(369, 800), ThemeMode.dark, 1.0),
    ]) {
      await captureScreen(
        t,
        'pro63$suffix',
        ReviewsScreen(api: api),
        logical: size,
        mode: mode,
        textScale: scale,
        settle: (t) async {
          await t.pumpAndSettle();
          await t.ensureVisible(find.byKey(const Key('my-rating')));
          await t.tap(find.byKey(const Key('my-rating')));
          await t.pumpAndSettle();
        },
      );
    }
    final disputesApi = tripApi();
    disputesApi.disputesData.addAll([
      ProDispute(
        id: 'dp64a',
        bookingId: 'b64a',
        orderNumber: 'Z-100132',
        serviceTitle: 'Ремонт смесителя',
        reason: 'volume',
        description: 'Клиент не согласен с объёмом работ',
        status: 'open',
        createdAt: DateTime(2025, 1, 22, 14, 20),
      ),
      ProDispute(
        id: 'dp64b',
        bookingId: 'b64b',
        orderNumber: 'Z-100118',
        serviceTitle: 'Замена смесителя',
        reason: 'price',
        description: 'Вопрос по стоимости материалов',
        status: 'resolved',
        createdAt: DateTime(2025, 1, 18, 10, 5),
      ),
      ProDispute(
        id: 'dp64c',
        bookingId: 'b64c',
        orderNumber: 'Z-100104',
        serviceTitle: 'Установка смесителя',
        reason: 'quality',
        description: 'Претензия к качеству работ',
        status: 'rejected',
        createdAt: DateTime(2025, 1, 12, 16, 40),
      ),
    ]);
    await captureScreen(t, 'pro64', DisputesScreen(api: disputesApi));
    await captureScreen(
      t,
      'pro64_320',
      DisputesScreen(api: disputesApi),
      logical: const Size(320, 640),
      textScale: 2,
    );
    await captureScreen(t, 'pro76', SupportScreen(api: tripApi()));
  });

  testWidgets('capture account states 5 8 9', skip: !shotsEnabled, (t) async {
    final waiting = tripApi()
      ..meError = const JobsApiException(403, 'not_a_specialist');
    await captureScreen(
      t,
      'pro05',
      shell(waiting),
      logical: const Size(450, 800),
    );
    await captureScreen(
      t,
      'pro05-dark',
      shell(waiting),
      logical: const Size(450, 800),
      mode: ThemeMode.dark,
    );
    final restricted = tripApi()
      ..meError = const JobsApiException(403, 'account_restricted');
    await captureScreen(
      t,
      'pro08',
      shell(restricted),
      logical: const Size(450, 800),
    );
    await captureScreen(
      t,
      'pro08-dark',
      shell(restricted),
      logical: const Size(450, 800),
      mode: ThemeMode.dark,
    );
    final deactivated = tripApi()
      ..meError = const JobsApiException(403, 'specialist_deactivated');
    await captureScreen(
      t,
      'pro09',
      shell(deactivated),
      logical: const Size(450, 800),
    );
    await captureScreen(
      t,
      'pro09-dark',
      shell(deactivated),
      logical: const Size(450, 800),
      mode: ThemeMode.dark,
    );
  });

  testWidgets('capture empty states 81-88', skip: !shotsEnabled, (t) async {
    const logical = Size(369, 800);
    // Every state is captured light 369 dp, dark, and 320 dp / 2x text / kk.
    Future<void> shot(String name, Widget Function() screen, {Future<void> Function(WidgetTester)? settle}) async {
      await captureScreen(t, name, screen(), logical: logical, settle: settle);
      await captureScreen(t, '${name}_dark', screen(), logical: logical, mode: ThemeMode.dark, settle: settle);
      await captureScreen(t, '${name}_320', screen(), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'), settle: settle);
    }

    Future<void> ordersSeg(String name, String seg) async {
      final api = ui.FakeApi([]);
      await shot(
        name,
        () => shell(api),
        settle: (t) async {
          await selectOrderSegment(t, seg);
          final empty = find.byKey(const Key('jobs-empty'));
          final strings = Strings.of(t.element(empty));
          final title = switch (seg) {
            'seg-fresh' => 'noAssignedTitle',
            'seg-active' => 'activeEmptyTitle',
            'seg-history' => 'historyEmptyTitle',
            _ => throw ArgumentError.value(seg),
          };
          expect(
            find.descendant(of: empty, matching: find.text(strings[title])),
            findsOneWidget,
          );
        },
      );
    }

    await ordersSeg('pro81', 'seg-fresh');
    await ordersSeg('pro82', 'seg-active');
    await ordersSeg('pro83', 'seg-history');
    await shot('pro85', () => ReviewsScreen(api: ui.FakeApi([])));
    final offline = ui.FakeApi([])
      ..listError = const JobsApiException(0, 'offline');
    await shot(
      'pro86',
      () => shell(offline),
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-orders');
      },
    );
    final broken = ui.FakeApi([])
      ..listError = const JobsApiException(500, 'internal_error');
    await shot(
      'pro87',
      () => shell(broken),
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-orders');
      },
    );
    // Refs 86/87 compose as the home tab: brand header and the state only.
    await shot('pro86home', () => shell(offline));
    await shot('pro87home', () => shell(broken));
    final gated = tripApi()..listGate = Completer<void>();
    await shot(
      'pro88',
      () => shell(gated),
      settle: (t) async {
        await t.pump(const Duration(milliseconds: 100));
      },
    );
  });

  testWidgets('capture profile sub-screens', skip: !shotsEnabled, (t) async {
    Future<void> profileTap(
      String name,
      String key, {
      bool narrow = false,
      ui.FakeApi? api,
      String? secondKey,
      ThemeMode mode = ThemeMode.light,
    }) async {
      await captureScreen(
        t,
        name,
        shell(api ?? tripApi()),
        mode: mode,
        logical: narrow ? const Size(369, 800) : const Size(512, 768),
        settle: (t) async {
          await t.pumpAndSettle();
          await tab(t, 'tab-profile');
          for (var i = 0; i < 8; i++) {
            if (find.byKey(Key(key)).evaluate().isNotEmpty) break;
            await t.drag(find.byType(ListView).first, const Offset(0, -250));
            await t.pumpAndSettle();
          }
          await t.ensureVisible(find.byKey(Key(key)));
          await t.pumpAndSettle();
          await t.tap(find.byKey(Key(key)));
          await t.pumpAndSettle();
          if (secondKey != null) {
            await t.tap(find.byKey(Key(secondKey)));
            await t.pumpAndSettle();
          }
        },
      );
    }

    await profileTap('pro70', 'profile-app-settings');
    await profileTap('pro67', 'profile-data');
    await profileTap('pro68', 'profile-company');
    final specApi = tripApi();
    specApi.meData = const ProMe(
      name: 'Тестовый мастер',
      partnerName: 'Тестовая компания',
      available: true,
      publishedReviews: 0,
      totalReviews: 0,
      completedJobs: 0,
      specialtyRu: 'Мастер по сантехнике',
      specialtyKk: 'Сантехник шебері',
      specialtyEn: 'Plumber',
      verified: true,
      experienceYears: 7,
    );
    await profileTap('pro69', 'profile-spec', api: specApi);
    await profileTap('pro73', 'profile-security');
    await profileTap('pro76help', 'profile-help');
    await profileTap('pro70_dark', 'profile-app-settings', mode: ThemeMode.dark);
    await profileTap('pro73_dark', 'profile-security', mode: ThemeMode.dark);
    await profileTap('pro76help_dark', 'profile-help', mode: ThemeMode.dark);
    await profileTap('pro80', 'profile-app-settings', narrow: true, secondKey: 'settings-sign-out');
    await profileTap('pro71', 'profile-app-settings', narrow: true, secondKey: 'settings-language');
    await profileTap('pro72', 'profile-app-settings', narrow: true, secondKey: 'settings-theme');
    await captureScreen(t, 'pro74', PasskeyScope(passkeys: CapturePasskeys(), child: const ProfilePasskeyScreen()), statusInset: 34);
    await profileTap(
      'pro75',
      'profile-security',
      narrow: true,
      secondKey: 'security-devices',
    );
    // pro59 (company schedule, ref 59 at 800x1600) is captured separately with
    // its native aspect in 'capture company schedule 59 60' below.
  });

  testWidgets('capture support flows 77 78 79', skip: !shotsEnabled, (t) async {
    final empty = tripApi();
    await captureScreen(
      t,
      'pro77',
      SupportScreen(api: empty),
      logical: const Size(369, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('support-new')));
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'pro77f',
      SupportScreen(api: tripApi()),
      logical: const Size(369, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('support-new')));
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('support-message')),
          'При попытке принять заказ появляется ошибка. Приложение обновлено, интернет стабильный.',
        );
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'pro77n',
      SupportScreen(api: tripApi()),
      logical: const Size(320, 640),
      mode: ThemeMode.dark,
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('support-new')));
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('support-message')),
          'При попытке принять заказ появляется ошибка. Приложение обновлено, интернет стабильный.',
        );
        await t.pumpAndSettle();
      },
    );
    final seeded = tripApi();
    seeded.supportData.add(
      SupportReq(
        id: 'sr1',
        category: 'order',
        message: 'Не открывается заказ, нужна помощь',
        status: 'open',
        createdAt: DateTime(2026, 12, 14, 10, 30),
      ),
    );
    seeded.supportMsgs['sr1'] = [
      ThreadMsg(
        id: 'm1',
        authorRole: 'pro',
        body: 'Здравствуйте! Не могу открыть детали заказа. Пишет ошибку доступа.',
        createdAt: DateTime(2026, 12, 14, 10, 30),
      ),
      ThreadMsg(
        id: 'm2',
        authorRole: 'control',
        body: 'Здравствуйте! Проверяем информацию. Вернёмся с ответом в ближайшее время.',
        createdAt: DateTime(2026, 12, 14, 10, 40),
      ),
      ThreadMsg(
        id: 'm3',
        authorRole: 'control',
        body: 'Проблема устранена. Попробуйте открыть заказ ещё раз.',
        createdAt: DateTime(2026, 12, 15, 9, 3),
      ),
      ThreadMsg(
        id: 'm4',
        authorRole: 'pro',
        body: 'Спасибо, всё работает!',
        createdAt: DateTime(2026, 12, 15, 9, 5),
      ),
    ];
    await captureScreen(
      t,
      'pro78',
      SupportScreen(api: seeded),
      logical: const Size(369, 800),
    );
    await captureScreen(
      t,
      'pro79',
      SupportScreen(api: seeded),
      logical: const Size(369, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('support-sr1')));
        await t.pumpAndSettle();
      },
    );
    for (final (suffix, size, mode) in [
      ('320', const Size(320, 800), ThemeMode.light),
      ('dark', const Size(369, 800), ThemeMode.dark),
    ]) {
      await captureScreen(t, 'pro78_$suffix', SupportScreen(api: seeded), logical: size, mode: mode);
      await captureScreen(
        t,
        'pro79_$suffix',
        SupportScreen(api: seeded),
        logical: size,
        mode: mode,
        settle: (t) async {
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('support-sr1')));
          await t.pumpAndSettle();
        },
      );
      await captureScreen(t, 'pro76_$suffix', ProfileHelpScreen(api: seeded), logical: size, mode: mode);
    }
    // Ref 37: the reschedule decision reaches Pro as a support thread reply
    // (no structured result screen/endpoint exists) - captured as-is.
    final reschedule = tripApi();
    reschedule.supportData.add(
      SupportReq(
        id: 'sr37',
        category: 'order',
        bookingId: 'b37',
        message: 'Прошу перенести заказ на 30 января, 14:00',
        status: 'answered',
        reply: 'Клиент согласовал перенос',
        createdAt: DateTime(2026, 12, 14, 10, 30),
      ),
    );
    reschedule.supportMsgs['sr37'] = [
      ThreadMsg(
        id: 'm1',
        authorRole: 'pro',
        body: 'Прошу перенести заказ на 30 января, 14:00. Клиент подтвердил по телефону.',
        createdAt: DateTime(2026, 12, 14, 10, 30),
      ),
      ThreadMsg(
        id: 'm2',
        authorRole: 'control',
        body: 'Клиент согласовал перенос. Жду вас в новое время.',
        createdAt: DateTime(2026, 12, 14, 11, 0),
      ),
    ];
    await captureScreen(
      t,
      'pro37',
      SupportScreen(api: reschedule),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('support-sr37')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture sign-in 2 3', skip: !shotsEnabled, (t) async {
    IdentitySession fakeSession() => IdentitySession(
      config: IdentityConfig.forApp(
        IdentityApp.pro,
        issuer: 'https://idp.test/realms/zangar-dev',
      ),
      store: InMemoryStore(),
      browser: _FakeBrowser(),
    );
    await captureScreen(
      t,
      'pro02',
      SignInScreen(
        auth: ProAuth(session: fakeSession()),
        settings: AppSettings(),
      ),
      logical: const Size(450, 800), // reference aspect 9:16
    );
    await captureScreen(
      t,
      'pro02-dark',
      SignInScreen(
        auth: ProAuth(session: fakeSession()),
        settings: AppSettings(),
      ),
      logical: const Size(450, 800),
      mode: ThemeMode.dark,
    );
    await captureScreen(
      t,
      'pro02-filled',
      SignInScreen(
        auth: ProAuth(session: fakeSession()),
        settings: AppSettings(),
      ),
      logical: const Size(450, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('phone-field')),
          '+7 701 123 45 67',
        );
        await t.pump();
      },
    );
    await captureScreen(
      t,
      'pro03',
      SignInScreen(
        auth: ProAuth(session: fakeSession()),
        requestPhoneCode: (phone) async => NativePhoneChallenge(
          txn: 'capture-txn',
          codeLength: 6,
          resendAfter: const Duration(seconds: 60),
          expiresIn: const Duration(minutes: 5),
          cooldown: false,
          pkce: PkceSession(),
          sentAt: DateTime.now(),
        ),
        verifyPhoneCode: (challenge, code) async {},
      ),
      logical: const Size(450, 800),
      statusInset: 24,
      settle: (t) async {
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('phone-field')), '+77019990003');
        await t.pump();
        await t.tap(find.byKey(const Key('phone-submit')));
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'pro03-dark',
      SignInScreen(
        auth: ProAuth(session: fakeSession()),
        requestPhoneCode: (phone) async => NativePhoneChallenge(
          txn: 'capture-txn',
          codeLength: 6,
          resendAfter: const Duration(seconds: 60),
          expiresIn: const Duration(minutes: 5),
          cooldown: false,
          pkce: PkceSession(),
          sentAt: DateTime.now(),
        ),
        verifyPhoneCode: (challenge, code) async {},
      ),
      logical: const Size(450, 800),
      statusInset: 24,
      mode: ThemeMode.dark,
      settle: (t) async {
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('phone-field')), '+77019990003');
        await t.pump();
        await t.tap(find.byKey(const Key('phone-submit')));
        await t.pumpAndSettle();
      },
    );
  });
}

class _NoBrowser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}
