import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_screen.dart';

import 'support/fake_jobs.dart';

void main() {
  Job job(JobStatus st) => Job(
    id: 'j1',
    status: st,
    serviceTitle: 'Установка смесителя',
    slot: DateTime(2026, 12, 14, 14),
    street: 'ул. Абая, 150',
    apartment: '45',
    version: 1,
  );

  Future<void> open(WidgetTester t, FakeApi api, [JobStatus st = JobStatus.assigned]) async {
    await t.pumpWidget(MaterialApp(home: JobScreen(job: job(st), api: api)));
    await t.pumpAndSettle();
  }

  testWidgets('the specialist sees and opens the photos the customer attached', (t) async {
    final api = FakeApi([])..problemPhotoIds = ['a', 'b'];
    await open(t, api);
    await t.scrollUntilVisible(find.byKey(const Key('client-photo-b')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('client-photo-a')), findsOneWidget);
    await Scrollable.ensureVisible(t.element(find.byKey(const Key('client-photo-b'))), alignment: .5);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('client-photo-b')));
    await t.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(api.calls.where((c) => c == 'problem-url:b').length, 2, reason: 'the viewer asks for a fresh link');
  });

  testWidgets('no photos, no block', (t) async {
    await open(t, FakeApi([]));
    expect(find.byKey(const Key('client-photos')), findsNothing);
  });

  testWidgets('a failed load can be retried', (t) async {
    final api = FakeApi([])
      ..problemPhotoIds = ['a']
      ..problemPhotosError = const JobsApiException(0, 'offline');
    await open(t, api);
    await t.scrollUntilVisible(find.byKey(const Key('client-photos-retry')), 200, scrollable: find.byType(Scrollable).first);
    api.problemPhotosError = null;
    await Scrollable.ensureVisible(t.element(find.byKey(const Key('client-photos-retry'))), alignment: .5);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('client-photos-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('client-photo-a')), findsOneWidget);
  });

  Future<void> reveal(WidgetTester t, Key key) async {
    await t.scrollUntilVisible(find.byKey(key), 200, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(t.element(find.byKey(key)), alignment: .5);
    await t.pumpAndSettle();
  }

  testWidgets('a zoomed photo pans instead of turning the page', (t) async {
    await open(t, FakeApi([])..problemPhotoIds = ['a', 'b']);
    await reveal(t, const Key('client-photo-a'));
    await t.tap(find.byKey(const Key('client-photo-a')));
    await t.pumpAndSettle();
    final viewer = t.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    viewer.transformationController!.value = Matrix4.diagonal3Values(2.5, 2.5, 1);
    await t.pump();
    expect(t.widget<PageView>(find.byType(PageView)).physics, isA<NeverScrollableScrollPhysics>());
    viewer.transformationController!.value = Matrix4.identity();
    await t.pump();
    expect(t.widget<PageView>(find.byType(PageView)).physics, isNull);
  });

  testWidgets('a thumbnail that failed asks again after the viewer closes', (t) async {
    final api = FakeApi([])
      ..problemPhotoIds = ['a']
      ..problemUrlError = const JobsApiException(0, 'offline');
    await open(t, api);
    await reveal(t, const Key('client-photo-a'));
    await t.tap(find.byKey(const Key('client-photo-a')));
    await t.pumpAndSettle();
    api.problemUrlError = null;
    api.calls.clear();
    await t.tap(find.byType(CloseButton));
    await t.pumpAndSettle();
    expect(api.calls, contains('problem-url:a'));
  });
}
