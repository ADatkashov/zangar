import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/support/support_api.dart';
import 'package:zangar_control/ui/support_queue_screen.dart';
import 'package:zangar_design/zangar_design.dart';

SupportRequest request({String id = 's1', String category = 'payment'}) =>
    SupportRequest(
      id: id,
      category: category,
      message: 'Списали деньги дважды',
      createdAt: DateTime(2026, 12, 8, 12, 30),
    );

class FakeSupport implements SupportApi {
  FakeSupport([List<SupportRequest>? items]) : items = items ?? [];
  List<SupportRequest> items;
  Object? listError;
  Object? replyError;
  final replies = <String>[];
  var thread = <ThreadMessage>[];

  @override
  Future<List<SupportRequest>> list({String? status}) async {
    if (listError != null) throw listError!;
    return [
      for (final r in items)
        if (status == null || r.status == status) r,
    ];
  }

  @override
  Future<void> reply(String id, String text) async {
    replies.add('$id:$text');
    if (replyError != null) throw replyError!;
    items = [
      for (final x in items)
        x.id == id
            ? SupportRequest(
                id: x.id,
                category: x.category,
                message: x.message,
                createdAt: x.createdAt,
                bookingId: x.bookingId,
                status: 'answered',
                reply: text.trim(),
                repliedAt: x.createdAt,
                orderNumber: x.orderNumber,
                serviceTitle: x.serviceTitle,
                partnerName: x.partnerName,
                specialistName: x.specialistName,
                slot: x.slot,
              )
            : x,
    ];
    thread = [
      ...thread,
      ThreadMessage(
        id: 'm${thread.length}',
        authorRole: 'control',
        body: text.trim(),
        createdAt: DateTime(2026, 12, 15, 12),
      ),
    ];
  }

  @override
  Future<List<ThreadMessage>> messages(String id) async => List.of(thread);

  @override
  Future<String> photoViewUrl(String id, String photoId) async =>
      'https://storage.test/view/$photoId';
}

Future<void> pump(WidgetTester t, FakeSupport api, {VoidCallback? onHome, VoidCallback? onSettings}) async {
  t.view.physicalSize = const Size(400, 800) * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: SupportQueueScreen(api: api, onGoHome: onHome, onGoSettings: onSettings),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('support forwards both navigation callbacks after 403', (t) async {
    final api = FakeSupport()..listError = const ControlApiException(403, 'forbidden');
    final exits = <String>[];
    await pump(t, api, onHome: () => exits.add('home'), onSettings: () => exits.add('settings'));
    for (final name in ['home', 'settings']) {
      final button = find.byKey(Key('access-$name'));
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      await t.pumpAndSettle();
    }
    expect(exits, ['home', 'settings']);
  });

  testWidgets(
    'queue lists questions from the server; answering marks it answered',
    (t) async {
      final api = FakeSupport([request(), request(id: 's2', category: 'app')]);
      await pump(t, api);
      expect(find.byKey(const Key('support-s1')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('support-s1')),
          matching: find.text('Оплата'),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('support-s1')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('send-reply')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('send-reply')));
      await t.pumpAndSettle();
      expect(
        find.text('Напишите ответ.'),
        findsOneWidget,
      ); // empty reply is refused locally, nothing was sent
      expect(api.replies, isEmpty);
      await t.enterText(
        find.byKey(const Key('support-reply')),
        '  Вернём деньги  ',
      );
      await t.tap(find.byKey(const Key('send-reply')));
      await t.pumpAndSettle();
      expect(api.replies, ['s1:  Вернём деньги  ']);
      expect(
        find.text('Вернём деньги'),
        findsOneWidget,
      ); // the reply appears in the thread
      Navigator.of(t.element(find.byKey(const Key('support-detail')))).pop();
      await t.pumpAndSettle();
      // Answered requests stay in the all-list and leave the open segment.
      expect(find.byKey(const Key('support-s1')), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('sup-seg-open')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sup-seg-open')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('support-s1')), findsNothing);
      expect(find.byKey(const Key('support-s2')), findsOneWidget);
    },
  );

  testWidgets(
    'empty, failed (with retry) and forbidden states are shown honestly; a failed reply keeps the form',
    (t) async {
      final api = FakeSupport()..listError = StateError('offline');
      await pump(t, api);
      expect(find.byKey(const Key('support-error')), findsOneWidget);
      api.listError = const ControlApiException(403, 'forbidden');
      await t.tap(find.text('Повторить'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('support-forbidden')), findsOneWidget);
      api.listError = null;
      await t.tap(find.byKey(const Key('support-refresh')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('support-empty')), findsOneWidget);
      api.items = [request()];
      await t.tap(find.byKey(const Key('support-refresh')));
      await t.pumpAndSettle();
      api.replyError = StateError('offline');
      await t.tap(find.byKey(const Key('support-s1')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('support-reply')), 'Ответ');
      await t.tap(find.byKey(const Key('send-reply')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('reply-error')), findsOneWidget);
      expect(
        find.byKey(const Key('support-message')),
        findsOneWidget,
      ); // still on the question, text kept
    },
  );

  test('HttpSupportApi speaks the documented wire format', () async {
    final seen = <String>[];
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build();
      seen.add('${r.method} ${r.url.path} ${r is http.Request ? r.body : ''}');
      return http.Response(
        jsonEncode(
          r.method == 'GET'
              ? [
                  {
                    'id': 's1',
                    'category': 'payment',
                    'bookingId': null,
                    'message': 'Вопрос',
                    'status': 'open',
                    'createdAt': '2026-12-07T10:00:00+05:00',
                  },
                ]
              : {'id': 's1'},
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    final api = HttpSupportApi(baseUrl: 'https://x.test', send: send);
    final list = await api.list();
    expect(list.single.category, 'payment');
    await api.reply('s1', ' Ответ ');
    expect(seen, [
      'GET /api/v1/control/support-requests ',
      'POST /api/v1/control/support-requests/s1/reply {"reply":"Ответ"}',
    ]);
  });
}
