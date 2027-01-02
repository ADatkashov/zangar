import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException, HttpBackend;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/checkout/checkout_api.dart' show PhotoTicket;
import 'package:zangar_client/checkout/photo_io.dart' show PhotoSource;
import 'package:zangar_client/disputes/thread_controller.dart';
import 'package:zangar_client/disputes/threads_api.dart';
import 'package:zangar_client/shell/support_center.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'checkout_fakes.dart';
import 'orders_fakes.dart';
import 'support_test.dart' show FakeSupport;

/// In-memory server with the thread rules the real one applies: a message id replays, photos attach to
/// exactly one message, a decided dispute accepts nothing.
class FakeThreadsApi implements ThreadsApi {
  final store = <String, List<ThreadMessage>>{};
  final attempts = <({String id, String body, List<String> photoIds})>[];
  final reserved = <String>[];
  final confirmed = <String>[];
  final cancelled = <String>[];
  Object? loadError;
  Object? postError;
  Completer<void>? postGate;
  bool loseResponseOnce = false;
  bool photoLimit = false;
  int _photoSeq = 0;
  int _msgSeq = 0;

  static String keyOf(ThreadRef r) => switch (r) {
        DisputeThreadRef(:final bookingId, :final disputeId) => 'd:$bookingId:$disputeId',
        SupportThreadRef(:final supportId) => 's:$supportId',
      };

  void seed(ThreadRef ref, List<ThreadMessage> msgs) => store[keyOf(ref)] = List.of(msgs);

  ThreadMessage msg(String body, {String role = 'consumer', List<ThreadPhotoRef> photos = const []}) =>
      ThreadMessage(id: 'm${++_msgSeq}', authorRole: role, body: body, photos: photos, createdAt: DateTime(2026, 12, 12, 10, _msgSeq));

  @override
  Future<List<ThreadMessage>> threadMessages(ThreadRef ref) async {
    if (loadError != null) throw loadError!;
    return List.of(store[keyOf(ref)] ?? const []);
  }

  @override
  Future<ThreadMessage> postThreadMessage(ThreadRef ref, {required String id, required String body, List<String> photoIds = const []}) async {
    attempts.add((id: id, body: body, photoIds: List.of(photoIds)));
    if (postGate != null) await postGate!.future;
    if (postError != null) throw postError!;
    final list = store.putIfAbsent(keyOf(ref), () => []);
    final existing = list.where((m) => m.id == id);
    if (existing.isNotEmpty) return existing.single; // a retry replays
    final m = ThreadMessage(id: id, authorRole: 'consumer', body: body, photos: [for (final p in photoIds) ThreadPhotoRef(id: p, contentType: 'image/png', sizeBytes: 100, status: 'uploaded')], createdAt: DateTime(2026, 12, 12, 11, ++_msgSeq));
    list.add(m);
    if (loseResponseOnce) {
      loseResponseOnce = false;
      throw Exception('response lost');
    }
    return m;
  }

  @override
  Future<String> cancelDispute(String bookingId, String disputeId) async {
    cancelled.add(disputeId);
    return 'cancelled';
  }

  @override
  Future<PhotoTicket> reserveThreadPhoto(ThreadRef ref, String contentType, int sizeBytes) async {
    if (photoLimit) throw const BookingApiException(409, 'photo_limit');
    final id = 'tp${++_photoSeq}';
    reserved.add(id);
    return PhotoTicket(id: id, uploadUrl: 'https://storage.test/put/$id');
  }

  @override
  Future<void> confirmThreadPhoto(ThreadRef ref, String photoId) async => confirmed.add(photoId);

  @override
  Future<String> threadPhotoUrl(ThreadRef ref, String photoId) async => 'https://storage.test/thread/$photoId';
}

const _disputeRef = DisputeThreadRef('b1', 'd1');
const _supportRef = SupportThreadRef('s1');

ThreadController controller(FakeThreadsApi api, ThreadRef ref, {FakePicker? picker, FakeUploader? uploader, bool canPost = true}) =>
    ThreadController(api, ref, picker: picker ?? FakePicker(), uploader: uploader ?? FakeUploader(), canPost: canPost);

Future<void> reveal(WidgetTester t, String k) async {
  final f = find.byKey(Key(k));
  if (f.evaluate().isEmpty) {
    final lists = find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical);
    final scrollable = find.descendant(of: lists.last, matching: find.byType(Scrollable)).first;
    t.state<ScrollableState>(scrollable).position.jumpTo(0);
    await t.pump();
    await t.scrollUntilVisible(f, 300, scrollable: scrollable);
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String k) async {
  await reveal(t, k);
  await t.tap(find.byKey(Key(k)));
  await pause(t);
}

void main() {
  group('ThreadController', () {
    test('load shows the server messages oldest first; send appends and clears the draft', () async {
      final api = FakeThreadsApi()..seed(_disputeRef, [api0msg()]);
      final ctl = controller(api, _disputeRef);
      await ctl.load();
      expect(ctl.messages.single.body, 'Спор принят. Рассмотрим в течение суток.');
      expect(await ctl.send('  Добавил подробности  '), isNull);
      expect(ctl.messages.last.body, 'Добавил подробности');
      expect(api.attempts.single.body, 'Добавил подробности');
      expect(await ctl.send('   '), ThreadSend.empty);
      expect(api.attempts, hasLength(1));
    });

    test('a lost response retries with the same client id and does not duplicate', () async {
      final api = FakeThreadsApi()..loseResponseOnce = true;
      final ctl = controller(api, _disputeRef);
      await ctl.load();
      expect(await ctl.send('Привет'), ThreadSend.failed);
      expect(await ctl.send('Привет'), isNull);
      expect(api.attempts, hasLength(2));
      expect(api.attempts[0].id, api.attempts[1].id);
      expect(ctl.messages.where((m) => m.body == 'Привет'), hasLength(1));
    });

    test('editing the text after a failure starts a new message id', () async {
      final api = FakeThreadsApi()..postError = Exception('offline');
      final ctl = controller(api, _disputeRef);
      await ctl.load();
      expect(await ctl.send('Первый вариант'), ThreadSend.failed);
      api.postError = null;
      expect(await ctl.send('Второй вариант'), isNull);
      expect(api.attempts, hasLength(2));
      expect(api.attempts[0].id, isNot(api.attempts[1].id));
    });

    test('a double tap sends once', () async {
      final api = FakeThreadsApi()..postGate = Completer<void>();
      final ctl = controller(api, _disputeRef);
      await ctl.load();
      final first = ctl.send('Один раз');
      expect(await ctl.send('Один раз'), ThreadSend.busy);
      api.postGate!.complete();
      api.postGate = null;
      expect(await first, isNull);
      expect(api.attempts, hasLength(1));
    });

    test('photos upload before sending and attach to the message; photo_limit is a notice, not a crash', () async {
      final api = FakeThreadsApi();
      final picker = FakePicker(); // empty queue -> a real decoded PNG
      final uploader = FakeUploader();
      final ctl = controller(api, _disputeRef, picker: picker, uploader: uploader);
      await ctl.load();
      await ctl.addPhoto(PhotoSource.gallery);
      expect(api.reserved, hasLength(1));
      expect(uploader.puts, ['https://storage.test/put/tp1']);
      expect(api.confirmed, ['tp1']);
      expect(await ctl.send('С фото'), isNull);
      expect(api.attempts.single.photoIds, ['tp1']);
      expect(ctl.photos, isEmpty);

      api.photoLimit = true;
      await ctl.addPhoto(PhotoSource.gallery);
      expect(ctl.photos, isEmpty);
      expect(ctl.notice, 'thPhotoLimit');
    });

    test('409 invalid_state freezes the thread; cancelDispute withdraws exactly once', () async {
      final api = FakeThreadsApi()..postError = const BookingApiException(409, 'invalid_state');
      final ctl = controller(api, _disputeRef);
      await ctl.load();
      expect(await ctl.send('Уже решено'), ThreadSend.frozen);
      expect(ctl.canPost, isFalse);
      expect(await ctl.send('Ещё текст'), ThreadSend.frozen);

      final api2 = FakeThreadsApi();
      final ctl2 = controller(api2, _disputeRef);
      await ctl2.load();
      expect(await ctl2.cancelDispute(), isNull);
      expect(api2.cancelled, ['d1']);
      expect(ctl2.canPost, isFalse);
      expect(await ctl2.send('После отмены'), ThreadSend.frozen);

      final supportCtl = controller(FakeThreadsApi(), _supportRef);
      await supportCtl.load();
      expect(await supportCtl.cancelDispute(), ThreadSend.frozen); // a support thread cannot be cancelled this way
    });

    test('a support reply is a normal consumer message (the server reopens the request)', () async {
      final api = FakeThreadsApi();
      final ctl = controller(api, _supportRef);
      await ctl.load();
      expect(await ctl.send('Ещё вопрос'), isNull);
      expect(api.attempts.single.body, 'Ещё вопрос');
      expect(ctl.canPost, isTrue);
    });
  });

  group('HttpBackend threads wire format', () {
    test('dispute and support paths, bodies and the cancelled status', () async {
      final seen = <String>[];
      Future<http.Response> send(http.BaseRequest Function() build) async {
        final r = build();
        final body = r is http.Request ? r.body : '';
        seen.add('${r.method} ${r.url.path} $body');
        final p = r.url.path;
        Object payload;
        var status = 200;
        if (p.endsWith('/messages') && r.method == 'GET') {
          payload = [
            {'id': 'm1', 'authorRole': 'control', 'body': 'Принято', 'photos': [], 'createdAt': '2026-12-12T10:00:00+05:00'},
          ];
        } else if (p.endsWith('/messages')) {
          payload = {'id': 'm2', 'authorRole': 'consumer', 'body': 'Текст', 'photos': [], 'createdAt': '2026-12-12T10:05:00+05:00'};
          status = 201;
        } else if (p.endsWith('/cancel')) {
          payload = {'id': 'd1', 'bookingId': 'b1', 'reason': 'quality', 'description': 'x', 'status': 'cancelled', 'resolution': null, 'createdAt': '2026-12-12T09:00:00+05:00', 'resolvedAt': '2026-12-12T10:00:00+05:00'};
        } else if (p.endsWith('/photos') && r.method == 'POST') {
          payload = {'photo': {'id': 'p1', 'contentType': 'image/png', 'sizeBytes': 10, 'status': 'requested', 'createdAt': '2026-12-12T10:00:00+05:00'}, 'uploadUrl': 'https://storage.test/put/p1', 'expiresAt': '2026-12-12T11:00:00+05:00'};
          status = 201;
        } else if (p.endsWith('/view')) {
          payload = {'url': 'https://storage.test/view/p1', 'expiresAt': '2026-12-12T11:00:00+05:00'};
        } else if (p.endsWith('/disputes')) {
          payload = [
            {'id': 'd1', 'bookingId': 'b1', 'reason': 'quality', 'description': 'x', 'status': 'cancelled', 'resolution': null, 'createdAt': '2026-12-12T09:00:00+05:00', 'resolvedAt': null},
          ];
        } else {
          payload = {'id': 'p1', 'contentType': 'image/png', 'sizeBytes': 10, 'status': 'uploaded', 'createdAt': '2026-12-12T10:00:00+05:00'};
        }
        return http.Response(jsonEncode(payload), status, headers: {'content-type': 'application/json; charset=utf-8'});
      }

      final api = HttpBackend(baseUrl: 'https://x.test', send: send);
      final msgs = await api.threadMessages(_disputeRef);
      expect(msgs.single.authorRole, 'control');
      expect(msgs.single.createdAt, DateTime(2026, 12, 12, 10));
      await api.postThreadMessage(_disputeRef, id: 'client-1', body: 'Текст', photoIds: ['p1']);
      expect(await api.cancelDispute('b1', 'd1'), 'cancelled');
      final ticket = await api.reserveThreadPhoto(_supportRef, 'image/png', 10);
      expect(ticket.id, 'p1');
      await api.confirmThreadPhoto(_supportRef, 'p1');
      expect(await api.threadPhotoUrl(_supportRef, 'p1'), 'https://storage.test/view/p1');
      expect((await api.disputes('b1')).single.status, DisputeStatus.cancelled);
      expect(seen, [
        'GET /api/v1/booking-requests/b1/disputes/d1/messages ',
        'POST /api/v1/booking-requests/b1/disputes/d1/messages {"id":"client-1","body":"Текст","photoIds":["p1"]}',
        'POST /api/v1/booking-requests/b1/disputes/d1/cancel ',
        'POST /api/v1/me/support-requests/s1/photos {"contentType":"image/png","sizeBytes":10}',
        'POST /api/v1/me/support-requests/s1/photos/p1/confirm ',
        'GET /api/v1/me/support-requests/s1/photos/p1/view ',
        'GET /api/v1/booking-requests/b1/disputes ',
      ]);
    });
  });

  group('thread screens', () {
    testWidgets('dispute details: description, thread, photo attach, send, withdraw freezes the composer', (t) async {
      final threads = FakeThreadsApi()..seed(const DisputeThreadRef('f2', 'd1'), [ThreadMessage(id: 'm1', authorRole: 'control', body: 'Спор принят, смотрим фото.', photos: const [], createdAt: DateTime(2026, 12, 12, 10, 5))]);
      final backend = FakeBackend(services: [electrician])
        ..disputeList.add(const Dispute(id: 'd1', reason: DisputeReason.quality, description: 'Смеситель установлен, но протекает.', status: DisputeStatus.open));
      final orders = FakeOrdersApi([completedOrder('f2')..disputeOpen = true]);
      await signedIn(t, backend, openServices: false, orders: orders, threads: threads, size: const Size(400, 1200));
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      await tapKey(t, 'orders-tab-completed');
      await tapKey(t, 'order-card-f2');
      await tapKey(t, 'history-dispute-open');

      expect(find.byKey(const Key('thread-screen')), findsOneWidget);
      expect(find.byKey(const Key('dispute-description')), findsOneWidget);
      expect(find.text('Смеситель установлен, но протекает.'), findsOneWidget);
      expect(find.byKey(const Key('dispute-status')), findsOneWidget);
      expect(find.text('Спор принят, смотрим фото.'), findsOneWidget);
      expect(find.textContaining('Поддержка ZANGAR'), findsOneWidget);
      expect(find.byKey(const Key('thread-cancel-dispute')), findsOneWidget);
      expect(find.byKey(const Key('thread-input')), findsOneWidget);

      await tapKey(t, 'thread-attach');
      await tapKey(t, 'thread-photo-gallery');
      await pause(t);
      await t.enterText(find.byKey(const Key('thread-input')), 'Прикладываю фото протечки');
      await tapKey(t, 'thread-send');
      expect(find.text('Прикладываю фото протечки'), findsOneWidget);
      expect(threads.attempts.single.photoIds, ['tp1']);

      await tapKey(t, 'thread-cancel-dispute');
      expect(find.text('Отменить спор?'), findsOneWidget);
      await t.tap(find.byKey(const Key('thread-cancel-confirm')));
      await pause(t);
      expect(threads.cancelled, ['d1']);
      expect(find.byKey(const Key('thread-frozen')), findsOneWidget);
      expect(find.byKey(const Key('thread-input')), findsNothing);
    });

    testWidgets('support thread: opening message, the answer, and a reply', (t) async {
      final supportApi = FakeSupport();
      final request = SupportRequest(id: 's1', category: SupportCategory.order, message: 'Не назначен мастер', answered: true, reply: 'Мастер назначен', createdAt: DateTime(2026, 12, 6, 14, 20), repliedAt: DateTime(2026, 12, 6, 15, 5));
      supportApi.stored.add(request);
      final center = SupportCenter(remote: supportApi);
      final threads = FakeThreadsApi()..seed(_supportRef, [ThreadMessage(id: 'm1', authorRole: 'control', body: 'Здравствуйте! Мастер назначен.', photos: const [], createdAt: DateTime(2026, 12, 6, 15, 5))]);
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, support: center, threads: threads);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await tapKey(t, 'menu-support');
      await tapKey(t, 'support-appeals');
      await t.tap(find.byKey(const Key('appeals-filter-closed')));
      await pause(t);
      await tapKey(t, 'support-request-s1');

      expect(find.byKey(const Key('thread-screen')), findsOneWidget);
      expect(find.text('Не назначен мастер'), findsWidgets); // header preview + the opening bubble
      expect(find.text('Здравствуйте! Мастер назначен.'), findsOneWidget);
      expect(find.byKey(const Key('thread-input')), findsOneWidget);

      await t.enterText(find.byKey(const Key('thread-input')), 'Недописанный ответ');
      await t.pump();
      await t.binding.handlePopRoute();
      await pause(t);
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await tapKey(t, 'unsaved-stay');
      expect(find.text('Недописанный ответ'), findsOneWidget);

      await t.enterText(find.byKey(const Key('thread-input')), 'Мастер ещё не приехал');
      await tapKey(t, 'thread-send');
      expect(find.text('Мастер ещё не приехал'), findsOneWidget);
      expect(threads.attempts.single.body, 'Мастер ещё не приехал');

      expect(t.getSize(find.byKey(const Key('checkout-back'))).shortestSide, greaterThanOrEqualTo(48));
      await t.tap(find.byKey(const Key('checkout-back')));
      await pause(t);
      expect(find.byKey(const Key('support-request-s1')), findsOneWidget); // back on appeals, status reloaded
    });

    testWidgets('creating an appeal attaches photos uploaded against the future request id', (t) async {
      final supportApi = FakeSupport();
      final center = SupportCenter(remote: supportApi);
      final threads = FakeThreadsApi();
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, support: center, threads: threads);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await tapKey(t, 'menu-support');
      await tapKey(t, 'support-create');
      await tapKey(t, 'support-add-photo');
      await tapKey(t, 'support-photo-gallery');
      await pause(t);
      expect(find.byKey(const Key('support-draft-photo-0')), findsOneWidget);
      expect(threads.reserved, ['tp1']);
      expect(threads.confirmed, ['tp1']);
      await t.enterText(find.byKey(const Key('support-message')), 'Сломался экран при оплате');
      await tapKey(t, 'support-send');
      expect(supportApi.created.single.photoIds, ['tp1']);
      expect(find.byKey(const Key('support-draft-photo-0')), findsNothing); // drafts reset after a successful send
    });

    testWidgets('a tap on an attached photo removes it from the new appeal', (t) async {
      final threads = FakeThreadsApi();
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, support: SupportCenter(remote: FakeSupport()), threads: threads);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await tapKey(t, 'menu-support');
      await tapKey(t, 'support-create');
      await tapKey(t, 'support-add-photo');
      await tapKey(t, 'support-photo-gallery');
      await pause(t);
      await tapKey(t, 'support-draft-remove-0');
      expect(find.byKey(const Key('support-draft-photo-0')), findsNothing);
    });

    testWidgets('a server opening row (attachments at creation) is not duplicated by the synthesized opening', (t) async {
      final supportApi = FakeSupport();
      final request = SupportRequest(id: 's1', category: SupportCategory.order, message: 'Не назначен мастер', answered: false, createdAt: DateTime(2026, 12, 6, 14, 20));
      supportApi.stored.add(request);
      final center = SupportCenter(remote: supportApi);
      final threads = FakeThreadsApi()
        ..seed(_supportRef, [
          ThreadMessage(
            id: 'opening-row',
            authorRole: 'consumer',
            body: 'Не назначен мастер',
            photos: const [ThreadPhotoRef(id: 'tp1', contentType: 'image/png', sizeBytes: 100, status: 'uploaded')],
            createdAt: DateTime(2026, 12, 6, 14, 20),
          ),
        ]);
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, support: center, threads: threads);
      await t.tap(find.byKey(const Key('tab-profile')));
      await pause(t);
      await tapKey(t, 'menu-support');
      await tapKey(t, 'support-appeals');
      await tapKey(t, 'support-request-s1');
      await pause(t);
      expect(find.byKey(const Key('thread-message-opening-row')), findsOneWidget);
      expect(find.text('Не назначен мастер'), findsWidgets); // header preview + the real opening row (synthesized one yields)
    });

    testWidgets('a resolved dispute shows the resolution and no composer', (t) async {
      final threads = FakeThreadsApi();
      final backend = FakeBackend(services: [electrician])
        ..disputeList.add(const Dispute(id: 'd1', reason: DisputeReason.price, description: 'Завышена цена', status: DisputeStatus.resolved, resolution: 'Цена исправлена'));
      final orders = FakeOrdersApi([completedOrder('f3')..disputeOpen = true]);
      // The fake orders detail always reports the brief as open; the loaded dispute list wins.
      await signedIn(t, backend, openServices: false, orders: orders, threads: threads);
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      await tapKey(t, 'orders-tab-completed');
      await tapKey(t, 'order-card-f3');
      await tapKey(t, 'history-dispute-open');
      expect(find.byKey(const Key('dispute-resolution')), findsOneWidget);
      expect(find.text('Цена исправлена'), findsOneWidget);
      expect(find.byKey(const Key('thread-input')), findsNothing);
      expect(find.byKey(const Key('thread-frozen')), findsOneWidget);
    });
  });
}

/// A seeded control message (the store is per-ref; the id is stable for the replay assertions).
ThreadMessage api0msg() => ThreadMessage(id: 'm1', authorRole: 'control', body: 'Спор принят. Рассмотрим в течение суток.', photos: const [], createdAt: DateTime(2026, 12, 12, 10));
