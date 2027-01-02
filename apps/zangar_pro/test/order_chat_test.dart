import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_push/zangar_push.dart';

import '../../../packages/zangar_chat/test/support/fake_chat_api.dart';
import 'support/fake_jobs.dart' show FakeApi, job;

class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

class _Auth extends ProAuth {
  _Auth(IdentitySession s, this._p) : super(session: s);
  ProAuthPhase _p;
  @override
  ProAuthPhase get phase => _p;
  void set(ProAuthPhase p) {
    _p = p;
    notifyListeners();
  }
}

class _Transport implements PushTransport {
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasPermission() async => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get tokenRefreshes => const Stream.empty();
  @override
  Stream<PushMessage> get foreground => const Stream.empty();
  @override
  Stream<PushMessage> get opened => const Stream.empty();
  @override
  Future<PushMessage?> launchMessage() async => null;
  @override
  Future<void> showForeground(PushMessage message) async {}
  @override
  Future<void> deleteToken() async {}
}

const _tap = PushMessage(eventId: 'e1', action: 'order_message', bookingId: 'o1');

class _Rig {
  final api = FakeApi([job(JobStatus.accepted, id: 'o1', customerName: 'Айгерим Н.', orderNumber: 'ZG-7')]);
  final chatApi = FakeChatApi(side: ChatSide.specialist)..add('Жду вас');
  final saved = <String, String>{};
  late final ChatServices chat = ChatServices(
    api: chatApi,
    cache: ChatCache(store: ChatStore.memory(saved), account: () => 'spec-1'),
  );
  late final _Auth auth;
  late final PushService push;

  Future<void> boot(WidgetTester t, ProAuthPhase phase) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    final session = IdentitySession(
      config: IdentityConfig.forApp(IdentityApp.pro, issuer: 'https://idp.test/realms/zangar-dev'),
      store: InMemoryStore(),
      browser: _Browser(),
    );
    auth = _Auth(session, phase);
    push = PushService(
      app: PushApp.pro,
      transport: _Transport(),
      api: PushApi(baseUrl: 'https://api.test', send: (_) async => throw UnimplementedError()),
      storage: MemoryPushStorage(),
      locale: () => 'ru',
      enabled: false,
    );
    await t.pumpWidget(ProApp(auth: auth, api: api, push: push, chat: chat));
    await t.pumpAndSettle();
  }
}

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a message push opens the chat above its job, once; Back leads to the job with the badge', (t) async {
    final r = _Rig();
    await r.boot(t, ProAuthPhase.signedIn);
    r.push.onOpen!(_tap);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-chat')), findsOneWidget);
    expect(find.text('Айгерим Н.'), findsOneWidget);
    expect(find.text('Жду вас'), findsOneWidget);
    expect(find.text('Уже выезжаю'), findsOneWidget, reason: 'specialist quick replies');
    expect(r.push.suppressForeground!(_tap), isTrue);
    r.push.onOpen!(_tap);
    await t.pumpAndSettle();
    await _back(t);
    expect(find.byKey(const Key('order-chat')), findsNothing);
    expect(find.byKey(const Key('job-back')), findsOneWidget);
    expect(r.push.suppressForeground!(_tap), isFalse);
    r.chatApi.add('Подъезд 2');
    r.push.onForeground!(_tap);
    await t.pumpAndSettle();
    // 127:202813: the chat is the button in the job card, with the unread count on it.
    await t.ensureVisible(find.byKey(const Key('today-chat')));
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('today-chat')), matching: find.text('1')), findsOneWidget);
  });

  testWidgets('a completed job keeps a readable chat', (t) async {
    final r = _Rig();
    r.api.jobs = [job(JobStatus.completed, id: 'o1', customerName: 'Айгерим Н.', orderNumber: 'ZG-7')];
    r.chatApi
      ..canPost = false
      ..closedReason = ChatClosedReason.completed;
    await r.boot(t, ProAuthPhase.signedIn);
    r.push.onOpen!(_tap);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('chat-closed')), findsOneWidget);
    expect(find.byKey(const Key('chat-input')), findsNothing);
    await _back(t);
    await t.scrollUntilVisible(find.byKey(const Key('chat-entry')), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('История переписки'), findsOneWidget);
  });

  testWidgets('a message push that arrives signed out waits; expiry closes the chat and drops the copy', (t) async {
    final r = _Rig();
    await r.boot(t, ProAuthPhase.signedOut);
    r.push.onOpen!(_tap);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-chat')), findsNothing);
    r.auth.set(ProAuthPhase.signedIn);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-chat')), findsOneWidget);
    expect(r.saved, isNotEmpty);
    r.auth.set(ProAuthPhase.sessionExpired);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('order-chat')), findsNothing);
    expect(r.saved, isEmpty);
  });
}
