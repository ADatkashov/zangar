import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/dispute_detail_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_fixtures.dart' show FakePhotoPicker, FakePhotoUploader;
import 'order_fixtures.dart' show FakeApi, pump;
import 'support/order_fixture.dart';

void main() {
  testWidgets('disputes: partner-wide list, status filter reaches the server, tap opens the order', (t) async {
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Электрик', number: 'Z-100030')]);
    api.disputeListData = [
      PartnerDisputeItem(
        id: 'd1',
        bookingId: 'done1',
        orderNumber: 'Z-100030',
        serviceTitle: 'Электрик',
        reason: 'quality',
        description: 'Розетка не работает',
        status: DisputeStatus.open,
        createdAt: DateTime(2026, 12, 10, 12),
      ),
    ];
    await pump(t, api, openQueue: false, size: const Size(400, 1200));
    await t.tap(find.byKey(const Key('tab-profile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-disputes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-card-d1')), findsOneWidget);
    expect(find.text('Розетка не работает'), findsOneWidget);
    expect(find.byKey(const Key('dispute-search')), findsOneWidget);
    expect(find.byKey(const Key('dispute-status-d1')), findsOneWidget);
    await t.enterText(find.byKey(const Key('dispute-search')), 'zzz-no-match');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('disputes-search-empty')), findsOneWidget);
    await t.enterText(find.byKey(const Key('dispute-search')), 'Розетка');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-card-d1')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('dispute-filter-resolved')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-filter-resolved')));
    await t.pumpAndSettle();
    expect(api.calls, contains('partnerDisputes:resolved'));
    await t.tap(find.byKey(const Key('dispute-filter-all')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-card-d1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-reason')), findsOneWidget); // the dispute detail opened (ref 32)
    expect(find.byKey(const Key('dispute-tab-thread')), findsOneWidget);
  });

  testWidgets('dispute detail: essence, positions, thread send with a photo, decided freeze', (t) async {
    final now = DateTime(2026, 12, 16, 16, 42);
    final api = FakeApi([namedOrder(OrderStatus.completed, 'done1', 'Сантехник', number: 'Z-100030')]);
    api.disputeThreads['done1:d1'] = [
      ThreadMessage(
        id: 'm1',
        authorRole: 'consumer',
        body: 'Просьба устранить протечку',
        photos: [ThreadPhoto(id: 'tp-open', contentType: 'image/jpeg', sizeBytes: 4096, status: 'uploaded', createdAt: now)],
        createdAt: now,
      ),
      ThreadMessage(
        id: 'm2',
        authorRole: 'business',
        body: 'Готовы выехать повторно',
        photos: const [],
        createdAt: now.add(const Duration(minutes: 28)),
      ),
    ];
    Future<void> open(DisputeStatus status, {String? resolution}) async {
      await t.pumpWidget(
        MaterialApp(
          theme: zangarLightTheme(),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: DisputeDetailScreen(
            api: api,
            bookingId: 'done1',
            disputeId: 'd1',
            orderNumber: 'Z-100030',
            serviceTitle: 'Сантехник',
            reason: 'quality',
            description: 'Розетка не работает',
            status: status,
            resolution: resolution,
            createdAt: now,
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await open(DisputeStatus.open);
    expect(find.byKey(const Key('dispute-reason')), findsOneWidget);
    await t.scrollUntilVisible(find.text('Просьба устранить протечку'), 100, scrollable: find.byType(Scrollable).last);
    await t.pumpAndSettle();
    expect(find.text('Просьба устранить протечку'), findsOneWidget); // consumer position (details tab)
    expect(find.text('Готовы выехать повторно'), findsOneWidget); // company position
    await t.scrollUntilVisible(find.byKey(const Key('dispute-evidence-tp-open')), -100, scrollable: find.byType(Scrollable).last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-evidence-tp-open')), findsOneWidget);
    // thread: send a text reply as the business
    await t.tap(find.byKey(const Key('dispute-tab-thread')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('dispute-composer-input')), 'Мастер приедет завтра в 10:00');
    await t.tap(find.byKey(const Key('dispute-send')));
    await t.pumpAndSettle();
    expect(api.calls.any((c) => c.startsWith('partnerPostDisputeMessage:d1:')), isTrue);
    await t.drag(find.byType(ListView).first, const Offset(0, -400));
    await t.pumpAndSettle();
    await t.pumpAndSettle();
    expect(find.text('Мастер приедет завтра в 10:00'), findsOneWidget);
    expect(api.disputeThreads['done1:d1']!.last.authorRole, 'business');
    // files tab lists the thread photos
    await t.tap(find.byKey(const Key('dispute-tab-files')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-file-tp-open')), findsOneWidget);

    // decided dispute: composer frozen, resolution visible
    await open(DisputeStatus.resolved, resolution: 'Мастер устранил по гарантии');
    await t.tap(find.byKey(const Key('dispute-tab-resolution')));
    await t.pumpAndSettle();
    expect(find.text('Мастер устранил по гарантии'), findsWidgets); // banner subtitle + resolution tab
    await t.tap(find.byKey(const Key('dispute-tab-thread')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dispute-closed-banner')), findsOneWidget);
    expect(find.byKey(const Key('dispute-composer-input')), findsNothing);
  });

  testWidgets('dispute detail: photo attach reserves, uploads, confirms, then sends', (t) async {
    final api = FakeApi([]);
    final uploader = FakePhotoUploader();
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: DisputeDetailScreen(
          api: api,
          bookingId: 'b1',
          disputeId: 'd9',
          reason: 'quality',
          description: 'Течёт смеситель',
          status: DisputeStatus.open,
          createdAt: DateTime(2026, 12, 16, 16, 42),
          photoPicker: FakePhotoPicker(
            base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII='),
          ),
          photoUploader: uploader,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-tab-thread')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-attach-photo')));
    await t.pumpAndSettle();
    expect(api.calls, contains('partnerReserveDisputePhoto:d9'));
    expect(uploader.puts, hasLength(1));
    expect(api.calls, contains('partnerConfirmDisputePhoto:d9:tp1'));
    await t.enterText(find.byKey(const Key('dispute-composer-input')), 'Фото узла после ремонта');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dispute-send')));
    await t.pumpAndSettle();
    expect(api.disputeThreads['b1:d9']!.single.photos.single.id, 'tp1');
    expect(find.byKey(const Key('dispute-photo-tp1')), findsOneWidget);
  });
}
