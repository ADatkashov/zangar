import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/disputes_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/ui/queue_screen.dart';
import 'package:zangar_design/zangar_design.dart';

Dispute dispute({String id = 'd1', String reason = 'no_show'}) => Dispute(
  id: id,
  bookingId: 'b-$id',
  reason: reason,
  description: 'Мастер не приехал',
  status: DisputeStatus.open,
  createdAt: DateTime(2026, 12, 8, 12, 30),
);

class FakeApi implements DisputesApi {
  FakeApi(this.items);
  List<Dispute> items;
  Object? listError;
  Object? resolveError;
  final calls = <String>[];
  var thread = <ThreadMessage>[];
  final sent = <String>[];
  final sentIds = <String?>[];
  bool loseSendAnswer = false;

  @override
  Future<List<Dispute>> list() async {
    if (listError != null) throw listError!;
    return List.of(items);
  }

  @override
  Future<Dispute> resolve(
    String id, {
    required DisputeOutcome outcome,
    required String resolution,
  }) async {
    calls.add('${outcome.name}:$id:$resolution');
    if (resolveError != null) throw resolveError!;
    final d = items.firstWhere((x) => x.id == id);
    final decided = Dispute(
      id: d.id,
      bookingId: d.bookingId,
      reason: d.reason,
      description: d.description,
      status: outcome == DisputeOutcome.resolved
          ? DisputeStatus.resolved
          : DisputeStatus.rejected,
      resolution: resolution,
      createdAt: d.createdAt,
      resolvedAt: d.createdAt,
      orderNumber: d.orderNumber,
      serviceTitle: d.serviceTitle,
      partnerName: d.partnerName,
      specialistName: d.specialistName,
      priceType: d.priceType,
      priceFrom: d.priceFrom,
      currency: d.currency,
      slot: d.slot,
      completedAt: d.completedAt,
    );
    items = [for (final x in items) x.id == id ? decided : x];
    return decided;
  }

  @override
  Future<List<ThreadMessage>> messages(String disputeId) async =>
      List.of(thread);

  @override
  Future<void> sendMessage(String disputeId, String body, {String? id}) async {
    sent.add(body);
    sentIds.add(id);
    if (loseSendAnswer) {
      loseSendAnswer = false;
      throw Exception('answer lost');
    }
    thread = [
      ...thread,
      ThreadMessage(
        id: 'm${thread.length}',
        authorRole: 'control',
        body: body,
        createdAt: DateTime(2026, 12, 15, 12),
      ),
    ];
  }

  @override
  Future<String> photoViewUrl(String disputeId, String photoId) async =>
      'https://storage.test/view/$photoId';
}

Future<void> pump(
  WidgetTester t,
  FakeApi api, {
  String lang = 'ru',
  Size size = const Size(400, 800),
  double textScale = 1,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      key: ObjectKey(api),
      debugShowCheckedModeBanner: false,
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) => supported.firstWhere(
        (s) => s.languageCode == l?.languageCode,
        orElse: () => const Locale('ru'),
      ),
      home: QueueScreen(api: api, onSignOut: () {}),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'queue: open reports are loaded from the server with their reason',
    (t) async {
      await pump(t, FakeApi([dispute(), dispute(id: 'd2', reason: 'price')]));
      expect(find.byKey(const Key('dispute-d1')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('dispute-d2')), matching: find.text('Цена')),
        findsOneWidget,
      );
      expect(
        find.text('Мастер не приехал'),
        findsNWidgets(4),
      ); // reason chip + reason label of d1 + the description of both reports
    },
  );

  testWidgets('empty, error with retry and forbidden states are explicit', (
    t,
  ) async {
    await pump(t, FakeApi([]));
    expect(find.byKey(const Key('queue-empty')), findsOneWidget);
    await pump(
      t,
      FakeApi([])..listError = const ControlApiException(502, 'http_502'),
    );
    expect(find.byKey(const Key('queue-error')), findsOneWidget);
    await pump(
      t,
      FakeApi([])..listError = const ControlApiException(403, 'forbidden'),
    );
    expect(find.byKey(const Key('forbidden')), findsOneWidget);
  });

  testWidgets(
    'deciding needs an explanation, sends one decision, and the list reloads without the decided report',
    (t) async {
      final api = FakeApi([dispute()]);
      await pump(t, api);
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('decide')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('decide')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('decide-error')), findsOneWidget);
      expect(api.calls, isEmpty);
      await t.ensureVisible(find.byKey(const Key('outcome-rejected')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('outcome-rejected')));
      await t.enterText(find.byKey(const Key('resolution')), 'Нет оснований');
      await t.ensureVisible(find.byKey(const Key('decide')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('decide')));
      await t.pumpAndSettle();
      expect(api.calls, ['rejected:d1:Нет оснований']);
      // The queue now lists every status: the decided dispute stays, marked rejected.
      expect(find.byKey(const Key('dispute-d1')), findsOneWidget);
      expect(find.text('Отклонено'), findsWidgets);
    },
  );

  testWidgets(
    'an already-decided answer closes the screen and shows the refreshed list',
    (t) async {
      final api = FakeApi([dispute()]);
      await pump(t, api);
      await t.tap(find.byKey(const Key('dispute-d1')));
      await t.pumpAndSettle();
      api
        ..resolveError = const ControlApiException(409, 'invalid_state')
        ..items = [];
      await t.ensureVisible(find.byKey(const Key('resolution')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('resolution')), 'x');
      await t.ensureVisible(find.byKey(const Key('decide')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('decide')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('queue-empty')), findsOneWidget);
    },
  );

  testWidgets(
    'English and 200 % text on a narrow screen render without overflow',
    (t) async {
      await pump(
        t,
        FakeApi([dispute()]),
        lang: 'en',
        size: const Size(320, 640),
        textScale: 2,
      );
      expect(find.text('No access'), findsNothing);
      expect(find.text('Disputes list'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('dispute chat: sending again after a lost answer keeps the message id', (t) async {
    final api = FakeApi([dispute()])..loseSendAnswer = true;
    await pump(t, api);
    await t.tap(find.byKey(const Key('dispute-d1')));
    await t.pumpAndSettle();
    final send = find.byKey(const Key('dispute-message-send'));
    await t.ensureVisible(send);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('dispute-message-input')), 'Пришлите фото');
    await t.tap(send);
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 5)); // the failure snackbar covers the button until it leaves
    await t.pumpAndSettle();
    await t.ensureVisible(send);
    await t.pumpAndSettle();
    await t.tap(send);
    await t.pumpAndSettle();
    expect(api.sentIds, hasLength(2));
    expect(api.sentIds.first, isNotNull);
    expect(api.sentIds.toSet(), hasLength(1));
  });
}
