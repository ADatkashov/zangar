import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/disputes_screen.dart';
import 'package:zangar_pro/ui/job_client_screen.dart';
import 'package:zangar_pro/ui/job_map_screen.dart';
import 'package:zangar_pro/ui/job_problem_screen.dart';
import 'package:zangar_pro/ui/job_reschedule_screen.dart';

import '../../../../packages/zangar_chat/test/support/fake_chat_api.dart';
import 'fake_jobs.dart';
import 'shot.dart';

/// V3.1 captures of the client/call, route, reschedule, problem and dispute screens at the Figma frame size (390x844),
/// with the sample data of the frames.
const _frame = Size(390, 844);

Job _job() {
  final now = CityTime.now();
  return Job(
    id: 'z42',
    status: JobStatus.accepted,
    serviceTitle: 'Замена смесителя',
    slot: DateTime(now.year, now.month, now.day, 14),
    slotEnd: DateTime(now.year, now.month, now.day, 15),
    street: 'ул. Абая, 24',
    apartment: '18',
    orderNumber: 'Z-100042',
    customerName: 'Алия Н.',
    latitude: 43.2389,
    longitude: 76.8897,
    version: 1,
  );
}

FakeApi _disputes({bool empty = false}) {
  final api = FakeApi([]);
  if (empty) return api;
  api.disputesData.add(
    ProDispute(
      id: 'dp27',
      bookingId: 'b27',
      orderNumber: 'Z-100027',
      serviceTitle: 'Сборка шкафа',
      reason: 'quality',
      description: 'Дверца закрывается неплотно',
      status: 'open',
      createdAt: DateTime(2026, 12, 27, 10),
    ),
  );
  api.disputeMsgs['dp27'] = [
    ThreadMsg(id: 'm1', authorRole: 'pro', body: 'Подрегулирую завтра', createdAt: DateTime(2026, 12, 27, 12)),
  ];
  return api;
}

/// The client screen with the order chat available, as in the app.
Widget _client(Job j) => Builder(
  builder: (_) => ChatScope(
    services: ChatServices(
      api: FakeChatApi(side: ChatSide.specialist),
      cache: ChatCache(store: ChatStore.memory(), account: () => 'spec-1'),
    ),
    child: JobClientScreen(api: FakeApi([j]), job: j),
  ),
);

Future<void> _looks(WidgetTester t, String name, Widget Function() screen, {Future<void> Function(WidgetTester)? settle}) async {
  await captureScreen(t, name, screen(), logical: _frame, statusInset: 44, settle: settle);
  await t.pumpWidget(const SizedBox());
  await captureScreen(t, '${name}_dark', screen(), logical: _frame, statusInset: 44, mode: ThemeMode.dark, settle: settle);
  await t.pumpWidget(const SizedBox());
  await captureScreen(t, '${name}_320', screen(), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'), settle: settle);
  await t.pumpWidget(const SizedBox());
}

Future<void> _open(WidgetTester t, String key) async {
  await t.pumpAndSettle();
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Widget _map() => JobMapScreen(
  job: _job(),
  onDirections: () {},
  routeLoader: (_, _) async => null,
  // The native map cannot render in a test; a flat surface stands in for it.
  mapBuilder: (_, _, _, _, _) => const ColoredBox(color: Color(0xFFEBE7E0)),
);

void registerV31CommsCaptures() {
  testWidgets('capture v31 client and call', skip: !shotsEnabled, (t) async {
    final j = _job();
    await _looks(t, 'v31_client', () => _client(j));
    await _looks(t, 'v31_call', () => _client(j), settle: (t) => _open(t, 'client-call'));
  });

  testWidgets('capture v31 route, reschedule, problem', skip: !shotsEnabled, (t) async {
    await _looks(t, 'v31_route', _map);
    await _looks(t, 'v31_reschedule', () => JobRescheduleScreen(api: FakeApi([_job()]), job: _job()));
    await _looks(t, 'v31_problem', () => JobProblemScreen(api: FakeApi([_job()]), job: _job()));
  });

  testWidgets('capture v31 disputes', skip: !shotsEnabled, (t) async {
    await _looks(t, 'v31_disputes', () => DisputesScreen(api: _disputes()));
    await _looks(t, 'v31_disputes_empty', () => DisputesScreen(api: _disputes(empty: true)));
    await _looks(t, 'v31_dispute', () => DisputesScreen(api: _disputes()), settle: (t) => _open(t, 'dispute-dp27'));
  });
}
