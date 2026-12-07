import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

Widget _host(Future<List<EvidencePhoto>> Function() load, Future<String> Function(String) url) => MaterialApp(
      theme: zangarLightTheme(),
      home: Scaffold(
        body: EvidencePhotos(load: load, viewUrl: url, title: 'Photos', emptyText: 'No photos', errorText: 'Load failed', retryLabel: 'Retry', viewFailedText: 'View failed', closeLabel: 'Close'),
      ),
    );

void main() {
  testWidgets('empty list says so', (tester) async {
    await tester.pumpWidget(_host(() async => const [], (_) async => 'x'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('evidence-empty')), findsOneWidget);
  });

  testWidgets('load failure offers retry and recovers', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_host(() async {
      if (++calls == 1) throw StateError('boom');
      return const [EvidencePhoto(id: 'p1', kindLabel: 'Before', sizeBytes: 2048)];
    }, (_) async => 'x'));
    await tester.pumpAndSettle();
    expect(find.text('Load failed'), findsOneWidget);
    await tester.tap(find.byKey(const Key('evidence-retry')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Before'), findsOneWidget);
  });

  testWidgets('every tap fetches a fresh view URL (never cached) and failure is announced', (tester) async {
    final asked = <String>[];
    await tester.pumpWidget(_host(
      () async => const [EvidencePhoto(id: 'p1', kindLabel: 'After', sizeBytes: 1)],
      (id) async {
        asked.add(id);
        throw StateError('no storage');
      },
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('evidence-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('evidence-p1')));
    await tester.pumpAndSettle();
    expect(asked, ['p1', 'p1']);
    expect(find.text('View failed'), findsOneWidget);
  });
}
