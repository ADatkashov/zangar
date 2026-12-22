import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/shell/support_center.dart';

import 'booking_test.dart' show FakeBackend, electrician, signedIn;

class FakeSupport implements SupportApi {
  final List<SupportRequest> stored = [];
  final List<({String id, List<String> photoIds})> created = [];
  bool offline = false;
  bool limit = false;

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
    stored.insert(0, r);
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
    await t.tap(find.byKey(const Key('support-category-field')));
    await t.pumpAndSettle();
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
    await t.tap(find.byKey(const Key('checkout-back')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('support-appeals')));
    await t.pumpAndSettle();
    expect(find.text('Списали деньги дважды'), findsOneWidget); // in "my appeals"
    expect(find.text('Открыто'), findsWidgets); // filter chip + status pill
    // Control answers; reopening the screen loads the reply from the server.
    final r = api.stored.single;
    api.stored[0] = SupportRequest(id: r.id, category: r.category, message: r.message, answered: true, reply: 'Вернём деньги', createdAt: r.createdAt, repliedAt: DateTime(2026, 12, 7, 12));
    await center.load();
    await t.pumpAndSettle();
    expect(find.byKey(Key('support-reply-${r.id}')), findsOneWidget);
    expect(find.text('Вернём деньги'), findsOneWidget);
  });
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
