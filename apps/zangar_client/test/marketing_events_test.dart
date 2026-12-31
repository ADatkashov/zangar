import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/marketing/growth_api.dart';
import 'package:zangar_client/marketing/search_reporter.dart';
import 'package:zangar_client/marketing/seen_probe.dart';

class _Growth implements GrowthApi {
  final sent = <(String, Map<String, Object>)>[];
  Object? error;

  @override
  Future<void> reportEvent(String name, {required String dedupeKey, Map<String, Object> props = const {}, String service = homeServicesDirection}) async {
    if (error != null) throw error!;
    sent.add((name, props));
  }

  @override
  Future<MyReferral> myReferral() async => throw UnimplementedError();
  @override
  Future<void> attachReferral(String code) async {}
  @override
  Future<void> attributionTouch(String source, String medium) async {}
}

void main() {
  test('a search is reported once, when flushed, without the query text', () async {
    final api = _Growth();
    final r = SearchReporter()
      ..observe('эле', 9)
      ..observe('электрик +7 701 000 00 00', 3, category: 'c1');
    expect(api.sent, isEmpty);
    r.flush(api);
    r.observe('электрик +7 701 000 00 00', 3, category: 'c1');
    r.flush(api);
    r.flush(api);
    expect(api.sent.map((e) => '${e.$1} ${e.$2}'), ['search_performed {results_count: 3, category: c1}']);
  });

  test('guests, empty queries, discarded searches and failures send nothing and break nothing', () async {
    final api = _Growth();
    (SearchReporter()..observe('a', 1)).flush(null);
    (SearchReporter()..observe('', 1)).flush(api);
    (SearchReporter()
          ..observe('a', 1)
          ..discard())
        .flush(api);
    expect(api.sent, isEmpty);
    (SearchReporter()..observe('a', 1)).flush(api..error = Exception('offline'));
    await Future<void>.delayed(Duration.zero);
  });

  testWidgets('something counts as seen only when it is really on screen, and once', (t) async {
    t.view.physicalSize = const Size(400, 600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var seen = 0;
    var active = false;
    late StateSetter set;
    await t.pumpWidget(MaterialApp(
      home: StatefulBuilder(builder: (context, setState) {
        set = setState;
        return SeenScope(
          active: active,
          child: ListView(children: [
            const SizedBox(height: 900),
            SeenProbe(onSeen: () => seen++, child: const SizedBox(height: 100)),
            const SizedBox(height: 900),
          ]),
        );
      }),
    ));
    await t.pumpAndSettle();
    set(() => active = true);
    await t.pumpAndSettle();
    expect(seen, 0, reason: 'below the fold');
    await t.drag(find.byType(ListView), const Offset(0, -500));
    await t.pumpAndSettle();
    expect(seen, 1);
    await t.drag(find.byType(ListView), const Offset(0, -200));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, 200));
    await t.pumpAndSettle();
    expect(seen, 1);
  });
}
