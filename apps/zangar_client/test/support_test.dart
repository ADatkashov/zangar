import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:zangar_client/disputes/thread_screens.dart';
import 'package:zangar_client/account/account_widgets.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_client/auth/auth_controller.dart' show SignInPhase;
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/shell/support_center.dart';
import 'package:zangar_client/shell/support_faq_screen.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'guest_test.dart' show bootGuest;
import 'support.dart' show nativeSignIn;

class FakeSupport implements SupportApi {
  final List<SupportRequest> stored = [];
  final List<({String id, List<String> photoIds})> created = [];
  bool offline = false;
  bool limit = false;
  /// The request is stored but its answer never arrives.
  bool loseAnswer = false;

  @override
  Future<List<SupportRequest>> listSupportRequests() async {
    if (offline) throw Exception('offline');
    return List.of(stored);
  }

  @override
  Future<SupportRequest> createSupportRequest(String id, SupportCategory category, String message, {List<String> photoIds = const []}) async {
    if (offline) throw Exception('offline');
    if (limit) throw const SupportLimitReached();
    created.add((id: id, photoIds: List.of(photoIds)));
    final r = SupportRequest(id: id, category: category, message: message, answered: false, createdAt: DateTime(2026, 12, 7, 10));
    stored
      ..removeWhere((s) => s.id == id)
      ..insert(0, r);
    if (loseAnswer) throw Exception('timeout');
    return r;
  }
}

void main() {
  test('send validates, maps server refusals and never shows a request the server did not accept', () async {
    final api = FakeSupport();
    final c = SupportCenter(remote: api);
    expect(await c.send(SupportCategory.app, 'abc'), SupportSend.tooShort);
    api.offline = true;
    expect(await c.send(SupportCategory.app, 'Не открывается экран'), SupportSend.failed);
    expect(c.items, isEmpty);
    api.offline = false;
    api.limit = true;
    expect(await c.send(SupportCategory.app, 'Не открывается экран'), SupportSend.limit);
    api.limit = false;
    expect(await c.send(SupportCategory.payment, '  Не открывается экран  '), SupportSend.sent);
    expect(c.items.single.message, 'Не открывается экран');
    expect(api.stored.length, 1);
    c.clear();
    expect(c.items, isEmpty);
  });

  test('a repeat after a lost answer keeps the id; a changed message gets its own', () async {
    final api = FakeSupport()..loseAnswer = true;
    final c = SupportCenter(remote: api);
    expect(await c.send(SupportCategory.app, 'Не открывается экран'), SupportSend.failed);
    api.loseAnswer = false;
    expect(await c.send(SupportCategory.app, 'Не открывается экран'), SupportSend.sent);
    expect(api.stored, hasLength(1));
    expect(await c.send(SupportCategory.app, 'Не открывается экран'), SupportSend.sent); // sent again on purpose: a new one
    expect(await c.send(SupportCategory.app, 'Другой вопрос'), SupportSend.sent);
    expect(api.stored, hasLength(3));
    // Once the list shows the unanswered one, the same words make a new appeal.
    api.loseAnswer = true;
    await c.send(SupportCategory.app, 'Третий вопрос');
    api.loseAnswer = false;
    await c.load();
    await c.send(SupportCategory.app, 'Третий вопрос');
    expect(api.stored, hasLength(5));
  });

  test('HttpBackend speaks the documented wire format, including the 422 limit', () async {
    final seen = <String>[];
    var limit = false;
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build();
      final body = r is http.Request ? r.body : '';
      seen.add('${r.method} ${r.url.path} $body');
      if (limit) return http.Response(jsonEncode({'code': 'support_limit', 'message': 'x', 'correlationId': 'c'}), 422, headers: {'content-type': 'application/json'});
      final one = {'id': 'a1', 'category': 'order', 'bookingId': null, 'message': 'Вопрос', 'status': 'answered', 'reply': 'Ответ', 'createdAt': '2026-12-07T10:00:00+05:00', 'repliedAt': '2026-12-07T11:00:00+05:00'};
      return http.Response(jsonEncode(r.method == 'GET' ? [one] : one), r.method == 'GET' ? 200 : 201, headers: {'content-type': 'application/json; charset=utf-8'});
    }

    final api = HttpBackend(baseUrl: 'https://x.test', send: send);
    final list = await api.listSupportRequests();
    expect(list.single.answered, isTrue);
    expect(list.single.reply, 'Ответ');
    await api.createSupportRequest('a1', SupportCategory.order, 'Вопрос');
    expect(seen, ['GET /api/v1/me/support-requests ', 'PUT /api/v1/me/support-requests/a1 {"category":"order","message":"Вопрос"}']);
    await api.createSupportRequest('a3', SupportCategory.app, 'Вопрос с фото', photoIds: ['tp1', 'tp2']);
    expect(seen.last, 'PUT /api/v1/me/support-requests/a3 {"category":"app","message":"Вопрос с фото","photoIds":["tp1","tp2"]}');
    limit = true;
    await expectLater(api.createSupportRequest('a2', SupportCategory.app, 'Вопрос'), throwsA(isA<SupportLimitReached>()));
  });

  testWidgets('Back keeps an unsent appeal until the customer confirms discard', (t) async {
    await openCreate(t, SupportCenter(remote: FakeSupport()));
    final message = find.byKey(const Key('support-message'));
    await t.enterText(message, 'Unsent appeal');
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('unsaved-stay')));
    await t.pumpAndSettle();
    expect(find.text('Unsent appeal'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('unsaved-leave')));
    await t.pumpAndSettle();
    expect(message, findsNothing);
    expect(find.byKey(const Key('support-create')), findsOneWidget);
  });

  testWidgets('customer writes a request and later sees the support reply', (t) async {
    final api = FakeSupport();
    final center = SupportCenter(remote: api);
    await openCreate(t, center);
    await t.tap(find.byKey(const Key('support-cat-payment')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('support-message')), 'abc');
    await t.tap(find.byKey(const Key('support-send')));
    await t.pumpAndSettle();
    expect(find.text('Опишите вопрос подробнее: минимум 5 символов.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('support-message')), 'Списали деньги дважды');
    await t.tap(find.byKey(const Key('support-send')));
    await t.pumpAndSettle();
    expect(api.stored.single.category, SupportCategory.payment);
    await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('support-appeals')));
    await t.pumpAndSettle();
    expect(find.textContaining('Ожидает ответа · '), findsOneWidget); // in "my appeals"
    expect(find.text('Списали деньги дважды'), findsNothing); // the frame's row has no preview
    // Control answers; reopening the screen loads the reply from the server.
    final r = api.stored.single;
    api.stored[0] = SupportRequest(id: r.id, category: r.category, message: r.message, answered: true, reply: 'Вернём деньги', createdAt: r.createdAt, repliedAt: DateTime(2026, 12, 7, 12));
    await center.load();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('appeals-filter-closed')));
    await t.pumpAndSettle();
    expect(find.textContaining('Есть ответ · '), findsOneWidget);
    await t.tap(find.byKey(Key('support-request-${r.id}')));
    await t.pumpAndSettle();
    expect(find.byType(SupportThreadScreen), findsOneWidget); // the reply is read in the thread
  });

  testWidgets('FAQ "write to support" opens the request form, sends, and Back returns to the FAQ', (t) async {
    final api = FakeSupport();
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, support: SupportCenter(remote: api));
    await openFaq(t);
    expect(find.text('Написать в поддержку'), findsOneWidget);
    await t.tap(find.byKey(const Key('faq-write-support')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('auth-guard-reason')), findsNothing);
    await t.enterText(find.byKey(const Key('support-message')), 'Не нашёл ответ в вопросах');
    await t.tap(find.byKey(const Key('support-send')));
    await t.pumpAndSettle();
    expect(api.stored.single.message, 'Не нашёл ответ в вопросах');
    expect(find.text('Обращение отправлено'), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('support-faq-page')), findsOneWidget);
  });

  testWidgets('a signed-out user is asked to sign in first; cancel stays, sign-in continues to the form', (t) async {
    final h = await bootGuest(t);
    Navigator.of(t.element(find.byKey(const Key('super-home')))).push(MaterialPageRoute<void>(builder: (_) => const SupportFaqScreen()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('faq-write-support')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('auth-guard-reason')), findsOneWidget);
    await t.tap(find.byKey(const Key('auth-guard-cancel')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('support-faq-page')), findsOneWidget);
    expect(find.byKey(const Key('support-message')), findsNothing);

    await t.tap(find.byKey(const Key('faq-write-support')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('auth-guard-login')));
    await pause(t);
    await nativeSignIn(t);
    await pause(t);
    expect(h.controller.phase, SignInPhase.signedIn);
    expect(find.byKey(const Key('support-message')), findsOneWidget);
  });

  testWidgets('guest Support row continues to the support screen after sign-in', (t) async {
    await bootGuest(t);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await t.scrollUntilVisible(find.byKey(const Key('guest-support')), 100, scrollable: find.descendant(of: find.byKey(const Key('guest-profile')), matching: find.byType(Scrollable)).first);
    await t.tap(find.byKey(const Key('guest-support')));
    await pause(t);
    await t.tap(find.byKey(const Key('auth-guard-login')));
    await pause(t);
    await nativeSignIn(t);
    await pause(t);
    expect(find.byKey(const Key('support-create')), findsOneWidget);
    expect(find.byKey(const Key('support-faq')), findsOneWidget);
  });

  for (final (lang, label) in [('ru', 'Написать в поддержку'), ('kk', 'Қолдау қызметіне жазу'), ('en', 'Contact support')]) {
    for (final brightness in Brightness.values) {
      testWidgets('FAQ support link: $lang, ${brightness.name}, 320 dp at 200% text', (t) async {
        t.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
        await signedIn(t, FakeBackend(services: [electrician]), size: const Size(320, 640), textScale: 2, lang: lang, openServices: false);
        await openFaq(t);
        final link = find.byKey(const Key('faq-write-support'));
        await t.scrollUntilVisible(link, 100, scrollable: find.descendant(of: find.byKey(const Key('support-faq-page')), matching: find.byType(Scrollable)).first);
        await t.ensureVisible(link);
        await t.pumpAndSettle();
        expect(find.text(label), findsOneWidget);
        expect(t.getSize(link).height, greaterThanOrEqualTo(48));
        expect(t.takeException(), isNull);
        await t.tap(link);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('support-message')), findsOneWidget);
      });
    }
  }
}

Future<void> openFaq(WidgetTester t) async {
  await t.tap(find.byKey(const Key('tab-profile')));
  await t.pumpAndSettle();
  for (final k in ['menu-support', 'support-faq']) {
    if (find.byKey(Key(k)).evaluate().isEmpty) await t.scrollUntilVisible(find.byKey(Key(k)), 100, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(find.byKey(Key(k)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(k)));
    await t.pumpAndSettle();
  }
}

Future<void> openCreate(WidgetTester t, SupportCenter center) async {
  await signedIn(t, FakeBackend(services: [electrician]), openServices: false, support: center);
  await t.tap(find.byKey(const Key('tab-profile')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('menu-support')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('support-create')));
  await t.pumpAndSettle();
}
