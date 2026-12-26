import 'package:zangar_phone_signin/zangar_phone_signin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';

import 'shot.dart';
import 'fake_jobs.dart' as ui show FakeApi, job;

import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_design/zangar_design.dart';

ProShell shell(ui.FakeApi api) =>
    ProShell(api: api, settings: AppSettings(), onSignOut: () {});

ui.FakeApi tripApi() {
  final now = CityTime.now();
  DateTime at(int h) => DateTime(now.year, now.month, now.day, h);
  return ui.FakeApi([
    ui.job(
      JobStatus.assigned,
      id: 'a',
      slot: at(14),
      title: 'Ремонт смесителя',
      orderNumber: 'Z-10458',
      customerName: 'Айнур М.',
    ),
    ui.job(
      JobStatus.inProgress,
      id: 'b',
      slot: at(10),
      slotEnd: at(12),
      title: 'Ремонт стиральной машины',
      orderNumber: 'Z-10453',
      customerName: 'Алия А.',
    ),
    ui.job(
      JobStatus.enRoute,
      id: 'c',
      slot: at(16),
      title: 'Прочистка канализации',
      orderNumber: 'Z-10447',
      customerName: 'Ерлан К.',
    ),
    ui.job(
      JobStatus.completed,
      id: 'd',
      slot: at(8),
      title: 'Замена розетки',
      orderNumber: 'Z-10432',
      customerName: 'Динара Н.',
    ),
  ]);
}

Future<void> tab(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> trio(WidgetTester t, String name, Widget Function() w) async {
  await captureScreen(t, name, w());
  await captureScreen(t, '${name}_dark', w(), mode: ThemeMode.dark);
  await captureScreen(
    t,
    '${name}_320',
    w(),
    logical: const Size(320, 640),
    textScale: 2,
    locale: const Locale('kk'),
  );
}

Future<void> selectOrderSegment(WidgetTester tester, String key) async {
  await tester.pumpAndSettle();
  await tab(tester, 'tab-orders');
  final segment = find.byKey(Key(key));
  // Preserve the narrow layout fixture and scroll any off-screen tab into reach.
  if (tester.view.physicalSize.width < 700 ||
      segment.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(segment);
    await tester.pumpAndSettle();
  }
  expect(segment.hitTestable(), findsOneWidget);
  await tester.tap(segment);
  await tester.pumpAndSettle();
}

/// Passkeys of the signed-in account for captures (names and days only, as the server returns them).
class CapturePasskeys implements Passkeys {
  @override
  Future<bool> supported() async => true;
  @override
  Future<List<Passkey>> list() async => [
        Passkey(id: 'a', label: 'Samsung Galaxy S24', createdAt: DateTime(2026, 12, 10)),
        Passkey(id: 'b', label: 'iPhone 15 Pro', createdAt: DateTime(2026, 12, 5)),
      ];
  @override
  Future<PasskeyRegistration> add() async => PasskeyRegistration.cancelled;
  @override
  Future<bool> remove(String id) async => true;
  @override
  Future<bool> shouldOffer() async => false;
  @override
  Future<void> markOffered() async {}
  @override
  Stream<void> get signedOut => const Stream.empty();
}
