import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/orders_api.dart';
import 'package:zangar_business/orders/review_complaints_api.dart';
import 'package:zangar_business/ui/reviews_screen.dart';

import 'order_fixtures.dart' show FakeApi;
import 'support/shot.dart';

class ComplainingApi extends FakeApi implements ReviewComplaintsApi {
  ComplainingApi(super.orders);
  Object? complaintError;
  Completer<String>? complaintGate;

  @override
  Future<String> complain(String reviewId, {required String reason, String comment = ''}) async {
    calls.add('complain:$reviewId:$reason:$comment');
    if (complaintError != null) throw complaintError!;
    return complaintGate?.future ?? Future.value('C-000123');
  }
}

ComplainingApi reviewedApi() {
  final api = ComplainingApi([
    Order(id: 'b1', version: 1, status: OrderStatus.completed, serviceTitle: 'Электрик', slot: DateTime(2026, 12, 8, 10), street: 'Абая 10', apartment: '25', orderNumber: 'ZG-1001'),
  ]);
  api.feedbackById['b1'] = OrderFeedback(review: OrderReview(id: 'rv1', rating: 1, comment: 'Мастер не приходил', createdAt: DateTime(2026, 12, 10, 12)));
  return api;
}

Widget screen(ComplainingApi api, [PartnerPermissions permissions = PartnerPermissions.open]) =>
    PartnerAccessScope(permissions: permissions, child: ReviewsScreen(api: api));

Future<void> pump(WidgetTester t, Widget home, {String lang = 'ru'}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(400, 900);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  ));
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> openAndPick(WidgetTester t, {String reason = 'not_order'}) async {
  await tapKey(t, 'review-report-rv1');
  await tapKey(t, 'review-reason-$reason');
}

bool sendEnabled(WidgetTester t) => t.widget<FilledButton>(find.byKey(const Key('review-report-send'))).onPressed != null;

void main() {
  testWidgets('the comment limit counts the units the server counts', (t) async {
    final api = reviewedApi();
    await pump(t, screen(api));
    await openAndPick(t);
    await t.enterText(find.byKey(const Key('review-report-comment')), '🙂' * 250);
    await t.enterText(find.byKey(const Key('review-report-comment')), '🙂' * 251);
    await tapKey(t, 'review-report-send');
    expect(api.calls, contains('complain:rv1:not_order:${'🙂' * 250}'));
  });

  testWidgets('a reason is required; the filed complaint number replaces the action until a manual refresh', (t) async {
    final api = reviewedApi();
    await pump(t, screen(api));
    await tapKey(t, 'review-report-rv1');
    expect(sendEnabled(t), isFalse);
    await tapKey(t, 'review-reason-not_order');
    await t.enterText(find.byKey(const Key('review-report-comment')), '  Не наш заказ  ');
    await tapKey(t, 'review-report-send');
    expect(api.calls, contains('complain:rv1:not_order:  Не наш заказ  '));
    expect(find.text('Жалоба C-000123 отправлена на рассмотрение.'), findsOneWidget);
    expect(find.byKey(const Key('review-report-rv1')), findsNothing);
    await tapKey(t, 'refresh-reviews');
    expect(find.byKey(const Key('review-report-rv1')), findsOneWidget);
  });

  testWidgets('409 complaint_open shows the server answer', (t) async {
    final api = reviewedApi()..complaintError = const OrdersApiException(409, 'complaint_open');
    await pump(t, screen(api));
    await openAndPick(t);
    await tapKey(t, 'review-report-send');
    expect(find.byKey(const Key('review-report-send')), findsNothing);
    expect(find.text('По этому отзыву уже есть открытая жалоба.'), findsOneWidget);
  });

  testWidgets('failures keep the form and can be retried', (t) async {
    final api = reviewedApi();
    await pump(t, screen(api));
    await openAndPick(t);
    for (final (error, text) in <(Object, String)>[
      (const OrdersApiException(404, 'review_not_found'), 'Отзыв не найден. Обновите список.'),
      (const OrdersApiException(403, 'insufficient_role'), 'Ваша роль не позволяет отправлять жалобы.'),
      (const OrdersApiException(500, 'http_500'), 'Не удалось отправить жалобу. Попробуйте ещё раз.'),
      (TimeoutException('slow'), 'Проверьте соединение и повторите.'),
    ]) {
      api.complaintError = error;
      await tapKey(t, 'review-report-send');
      expect(find.text(text), findsOneWidget);
    }
    api.complaintError = null;
    await tapKey(t, 'review-report-send');
    expect(find.byKey(const Key('review-complaint-state-rv1')), findsOneWidget);
  });

  testWidgets('while sending, the sheet cannot be sent twice or left', (t) async {
    final api = reviewedApi()..complaintGate = Completer<String>();
    await pump(t, screen(api));
    await openAndPick(t);
    await t.ensureVisible(find.byKey(const Key('review-report-send')));
    await t.tap(find.byKey(const Key('review-report-send')));
    await t.pump();
    expect(sendEnabled(t), isFalse);
    await t.tapAt(const Offset(10, 10));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('review-report-send')), findsOneWidget);
    api.complaintGate!.complete('C-000007');
    await t.pumpAndSettle();
    expect(find.text('Жалоба C-000007 отправлена на рассмотрение.'), findsOneWidget);
  });

  testWidgets('only roles with DISPUTES_WRITE get the action', (t) async {
    await pump(t, screen(reviewedApi(), const PartnerPermissions('STAFF', {'DISPUTES_READ'})));
    expect(find.text('Мастер не приходил'), findsOneWidget);
    expect(find.byKey(const Key('review-report-rv1')), findsNothing);
    await pump(t, screen(reviewedApi(), const PartnerPermissions('MANAGER', {'DISPUTES_WRITE'})));
    expect(find.byKey(const Key('review-report-rv1')), findsOneWidget);
  });

  testWidgets('kk and en strings', (t) async {
    for (final (lang, action, title) in [('kk', 'Пікірге шағымдану', 'Пікірге шағым'), ('en', 'Report review', 'Complaint about a review')]) {
      await t.pumpWidget(const SizedBox());
      await pump(t, screen(reviewedApi()), lang: lang);
      expect(find.text(action), findsOneWidget);
      await tapKey(t, 'review-report-rv1');
      expect(find.text(title), findsOneWidget);
    }
  });

  test('the client posts the contract body, reads the number and keeps the server error code', () async {
    late http.Request sent;
    var response = http.Response(jsonEncode({'number': 'C-000001'}), 201);
    final api = reviewComplaintsOf(HttpOrdersApi(
      baseUrl: 'http://x',
      send: (build) async {
        sent = build() as http.Request;
        return response;
      },
    ))!;
    expect(await api.complain('rv1', reason: 'abusive', comment: ' '), 'C-000001');
    expect('${sent.method} ${sent.url}', 'POST http://x/api/v1/partner/reviews/rv1/complaints');
    expect(jsonDecode(sent.body), {'reason': 'abusive'});
    response = http.Response(jsonEncode({'code': 'complaint_open'}), 409);
    await expectLater(api.complain('rv1', reason: 'other'), throwsA(isA<OrdersApiException>().having((e) => e.code, 'code', 'complaint_open')));
    response = http.Response('<html>', 502);
    await expectLater(api.complain('rv1', reason: 'other'), throwsA(isA<OrdersApiException>().having((e) => e.code, 'code', 'http_502')));
    expect(reviewComplaintsOf(FakeApi([])), isNull);
  });

  group('captures', () {
    Future<void> shot(WidgetTester t, String name, {Object? error, bool sheet = false, bool send = false, Locale locale = const Locale('ru'), ThemeMode mode = ThemeMode.light, double scale = 1, Size size = const Size(512, 1024)}) async {
      final api = reviewedApi()..complaintError = error;
      await captureScreen(t, name, screen(api), locale: locale, mode: mode, textScale: scale, logical: size, settle: (t) async {
        await t.pumpAndSettle();
        if (sheet || send) await openAndPick(t);
        if (send) await tapKey(t, 'review-report-send');
      });
    }

    testWidgets('list', (t) => shot(t, 'reviews'), skip: !shotsEnabled);
    testWidgets('sheet', (t) => shot(t, 'complaint_sheet', sheet: true), skip: !shotsEnabled);
    testWidgets('sent', (t) => shot(t, 'complaint_sent', send: true), skip: !shotsEnabled);
    testWidgets('open', (t) => shot(t, 'complaint_open', send: true, error: const OrdersApiException(409, 'complaint_open')), skip: !shotsEnabled);
    testWidgets('error dark', (t) => shot(t, 'complaint_error_dark', send: true, error: const OrdersApiException(500, 'x'), mode: ThemeMode.dark), skip: !shotsEnabled);
    testWidgets('kk small 200%', (t) => shot(t, 'complaint_sheet_kk_small_200', sheet: true, locale: const Locale('kk'), scale: 2, size: const Size(360, 640)), skip: !shotsEnabled);
  });
}
