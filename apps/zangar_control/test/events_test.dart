import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/events/events_api.dart';
import 'package:zangar_control/events/events_screen.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_design/zangar_design.dart';

PlatformEvent _event(
  String id,
  String code,
  String severity, {
  String kind = 'order',
}) => (
  id: id,
  kind: kind,
  code: code,
  severity: severity,
  refId: 'ref-$id',
  at: DateTime(2027, 1, 1, 14, 27),
);

class _Api implements EventsApi {
  final calls = <({int days, String severity, int offset})>[];
  Object? failure;
  List<PlatformEvent> items = [
    _event('o1', 'dispute_opened', 'warning'),
    _event('p1', 'payment_failed', 'critical', kind: 'payment'),
    _event('o2', 'brand_new_code', 'info'),
  ];
  int total = 3;

  @override
  Future<EventPage> platformEvents({
    required int days,
    String severity = '',
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add((days: days, severity: severity, offset: offset));
    if (failure != null) throw failure!;
    return (
      total: total,
      counts: (critical: 1, warning: 1, confirmation: 0, info: 1),
      items: severity.isEmpty
          ? items
          : items.where((e) => e.severity == severity).toList(),
    );
  }
}

Widget _app(Widget home) => MaterialApp(
  theme: zangarLightTheme(),
  locale: const Locale('ru'),
  supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

void main() {
  test('client sends the query and parses the page', () async {
    late Uri seen;
    final api = HttpControlOrdersApi(
      baseUrl: 'https://home.invalid',
      send: (build) async {
        seen = build().url;
        return http.Response(
          jsonEncode({
            'total': 1,
            'counts': {
              'critical': 0,
              'warning': 1,
              'confirmation': 0,
              'info': 0,
            },
            'items': [
              {
                'id': 'o9',
                'kind': 'order',
                'code': 'problem_reported',
                'severity': 'warning',
                'refId': 'b1',
                'at': '2027-01-01T14:27:00+05:00',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      },
    );
    final page = await api.platformEvents(
      days: 30,
      severity: 'warning',
      limit: 10,
      offset: 20,
    );
    expect(seen.path, '/api/v1/control/events');
    expect(seen.queryParameters, {
      'days': '30',
      'severity': 'warning',
      'limit': '10',
      'offset': '20',
    });
    expect(page.total, 1);
    expect(page.items.single.code, 'problem_reported');
    expect(page.items.single.at, DateTime(2027, 1, 1, 14, 27));
  });

  testWidgets(
    'shows counts, localized titles, unknown codes as a generic event, and filters by severity',
    (t) async {
      await t.binding.setSurfaceSize(const Size(900, 1400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final api = _Api();
      await t.pumpWidget(_app(EventsScreen(api: api)));
      await t.pumpAndSettle();
      expect(find.text('Открыт спор'), findsOneWidget);
      expect(find.text('Сбой оплаты заказа'), findsOneWidget);
      expect(
        find.text('Событие по заказу'),
        findsOneWidget,
      ); // unknown code, never a raw key
      expect(find.textContaining('ev.'), findsNothing);
      expect(api.calls.single.days, 7);

      await t.tap(find.byKey(const Key('ev-tab-critical')));
      await t.pumpAndSettle();
      expect(api.calls.last.severity, 'critical');
      expect(find.text('Сбой оплаты заказа'), findsOneWidget);
      expect(find.text('Открыт спор'), findsNothing);

      await t.tap(find.byKey(const Key('ev-days-30')));
      await t.pumpAndSettle();
      expect(api.calls.last.days, 30);
      expect(api.calls.last.offset, 0);
    },
  );

  testWidgets('empty, error and retry states; paging moves the offset', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final api = _Api()
      ..items = []
      ..total = 0;
    await t.pumpWidget(_app(EventsScreen(api: api)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ev-empty')), findsOneWidget);

    api.failure = Exception('down');
    await t.tap(find.byKey(const Key('ev-refresh')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ev-error')), findsOneWidget);

    api
      ..failure = null
      ..total = 120
      ..items = [_event('o1', 'completed', 'confirmation')];
    await t.tap(find.byKey(const Key('ev-retry')));
    await t.pumpAndSettle();
    expect(find.text('Заказ выполнен'), findsOneWidget);
    expect(find.text('Страница 1 из 3'), findsOneWidget);
    await t.tap(find.byKey(const Key('ev-next')));
    await t.pumpAndSettle();
    expect(api.calls.last.offset, 50);
    expect(find.text('Страница 2 из 3'), findsOneWidget);
  });

  testWidgets('phone: count tiles sit two per row, not one per row', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(_app(EventsScreen(api: _Api())));
    await t.pumpAndSettle();
    final all = t.getRect(find.byKey(const Key('ev-count-all')));
    final critical = t.getRect(find.byKey(const Key('ev-count-critical')));
    expect(critical.top, all.top); // same row
    expect(all.width, lessThan(180));
  });

  testWidgets('Back from the event center returns to the previous screen', (
    t,
  ) async {
    await t.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const Key('go'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => EventsScreen(api: _Api()),
                ),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('go')));
    await t.pumpAndSettle();
    expect(find.text('Центр событий'), findsWidgets);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('go')), findsOneWidget);
  });
}
