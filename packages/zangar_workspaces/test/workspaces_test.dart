import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

class MemoryStore implements WorkspaceStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class FakeProbe implements MembershipProbe {
  FakeProbe(this.result);
  MembershipResult result;
  @override
  Future<MembershipResult> check() async => result;
}

class HangingProbe implements MembershipProbe {
  final answer = Completer<MembershipResult>();
  @override
  Future<MembershipResult> check() => answer.future;
}

const member = MembershipResult(Membership.member, name: 'Salon');

WorkspaceModule module(WorkspaceDomain domain, MembershipProbe probe) =>
    WorkspaceModule(domain: domain, probe: probe, builder: (context) => Scaffold(
          body: Column(children: [
            Text('open ${domain.id}'),
            if (WorkspaceScope.switchable(context) != null)
              TextButton(
                key: const Key('switch'),
                onPressed: () => showWorkspaceSwitcher(context, WorkspaceScope.switchable(context)!),
                child: const Text('switch'),
              ),
          ]),
        ));

void main() {
  final home = FakeProbe(member);
  final beauty = FakeProbe(member);
  final store = MemoryStore();

  WorkspaceController controller() => WorkspaceController(modules: [
        module(WorkspaceDomain.homeServices, home),
        module(WorkspaceDomain.beauty, beauty),
      ], store: store);

  setUp(() {
    store.values.clear();
    home.result = member;
    beauty.result = member;
  });

  Future<HttpMembershipProbe> probe(int status, Object body) async => HttpMembershipProbe(
        url: Uri.parse('https://api.test/api/v1/partner/me'),
        send: (_) async => http.Response(jsonEncode(body), status),
      );

  test('only a definite answer decides membership', () async {
    Future<Membership> ask(int status, Object body) async => (await (await probe(status, body)).check()).membership;
    expect(await ask(200, {'name': 'A'}), Membership.member);
    expect(await ask(403, {'code': 'not_a_partner'}), Membership.notMember);
    expect(await ask(403, {'code': 'not_a_specialist'}), Membership.notMember);
    expect(await ask(403, {'code': 'forbidden'}), Membership.unknown);
    expect(await ask(403, {'code': 'account_restricted'}), Membership.unknown);
    expect(await ask(401, {}), Membership.unknown);
    expect(await ask(503, {}), Membership.unknown);
    final offline = HttpMembershipProbe(url: Uri.parse('https://api.test'), send: (_) => throw const FormatException());
    expect((await offline.check()).membership, Membership.unknown);
    final slow = HttpMembershipProbe(
        url: Uri.parse('https://api.test'), send: (_) => Completer<http.Response>().future, timeout: Duration.zero);
    expect((await slow.check()).membership, Membership.unknown);
  });

  test('one membership opens it without a switcher', () async {
    home.result = MembershipResult.notMember;
    final c = controller();
    await c.load();
    expect(c.status, WorkspaceStatus.ready);
    expect(c.current.domain, WorkspaceDomain.beauty);
    expect(c.canSwitch, isFalse);
  });

  test('two memberships allow a switch that is remembered', () async {
    final c = controller();
    await c.load();
    expect(c.current.domain, WorkspaceDomain.homeServices);
    expect(c.canSwitch, isTrue);
    await c.select(WorkspaceDomain.beauty);
    final next = controller();
    await next.load();
    expect(next.current.domain, WorkspaceDomain.beauty);
  });

  test('a link opens its domain before or after the check, and never a foreign one', () async {
    final early = controller();
    await early.open(WorkspaceDomain.beauty);
    await early.load();
    expect(early.current.domain, WorkspaceDomain.beauty);
    await early.select(WorkspaceDomain.homeServices);
    await early.refresh();
    expect(early.current.domain, WorkspaceDomain.homeServices, reason: 'the link is used once');

    store.values.clear();
    beauty.result = MembershipResult.notMember;
    final foreign = controller();
    await foreign.open(WorkspaceDomain.beauty);
    await foreign.load();
    expect(foreign.current.domain, WorkspaceDomain.homeServices);
  });

  test('a network failure never removes a membership', () async {
    final c = controller();
    await c.load();
    await c.select(WorkspaceDomain.beauty);
    home.result = MembershipResult.unknown;
    beauty.result = MembershipResult.unknown;
    final offline = controller();
    await offline.load();
    expect(offline.current.domain, WorkspaceDomain.beauty);
    expect(offline.canSwitch, isTrue);
  });

  test('a definite refusal drops the remembered domain', () async {
    final c = controller();
    await c.load();
    await c.select(WorkspaceDomain.beauty);
    beauty.result = MembershipResult.notMember;
    final next = controller();
    await next.load();
    expect(next.current.domain, WorkspaceDomain.homeServices);
    expect(next.canSwitch, isFalse);
  });

  test('nobody anywhere keeps the default domain for its onboarding', () async {
    home.result = beauty.result = MembershipResult.notMember;
    final c = controller();
    await c.load();
    expect(c.status, WorkspaceStatus.ready);
    expect(c.current.domain, WorkspaceDomain.homeServices);
  });

  test('not in the default domain and no answer elsewhere opens it and allows a retry', () async {
    home.result = MembershipResult.notMember;
    beauty.result = MembershipResult.unknown;
    final c = controller();
    await c.load();
    expect(c.status, WorkspaceStatus.ready);
    expect(c.current.domain, WorkspaceDomain.homeServices);
    expect(c.unchecked, isTrue);
    beauty.result = member;
    await c.refresh();
    expect(c.current.domain, WorkspaceDomain.beauty);
    expect(c.unchecked, isFalse);
  });

  test('a domain that hangs does not hold back the other, and is applied when it answers', () async {
    for (final hanging in WorkspaceDomain.values) {
      store.values.clear();
      final slow = HangingProbe();
      final other = FakeProbe(member);
      final c = WorkspaceController(modules: [
        module(WorkspaceDomain.homeServices, hanging == WorkspaceDomain.homeServices ? slow : other),
        module(WorkspaceDomain.beauty, hanging == WorkspaceDomain.beauty ? slow : other),
      ], store: store, grace: Duration.zero);
      final loading = c.load();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.status, WorkspaceStatus.ready, reason: '$hanging hangs');
      expect(c.current.domain, isNot(hanging));
      final open = c.current.domain;
      slow.answer.complete(member);
      await loading;
      expect(c.canSwitch, isTrue);
      expect(c.current.domain, open, reason: 'a late answer does not move the user');
    }
  });

  test('a stand-in for a slow default domain is not saved as the choice', () async {
    for (final answer in [member, MembershipResult.notMember]) {
      store.values.clear();
      final slow = HangingProbe();
      final c = WorkspaceController(modules: [
        module(WorkspaceDomain.homeServices, slow),
        module(WorkspaceDomain.beauty, beauty),
      ], store: store, grace: Duration.zero);
      final loading = c.load();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.current.domain, WorkspaceDomain.beauty);
      expect(jsonDecode(store.values[WorkspaceController.storeKey]!)['choice'], isNull);
      slow.answer.complete(answer);
      await loading;
      expect(c.current.domain, WorkspaceDomain.beauty, reason: 'a late answer does not move the user');

      home.result = answer;
      final next = controller();
      await next.load();
      expect(next.current.domain,
          answer == member ? WorkspaceDomain.homeServices : WorkspaceDomain.beauty, reason: '${answer.membership}');
    }
  });

  test('picking the open stand-in saves it', () async {
    final slow = HangingProbe();
    final c = WorkspaceController(modules: [
      module(WorkspaceDomain.homeServices, slow),
      module(WorkspaceDomain.beauty, beauty),
    ], store: store, grace: Duration.zero);
    unawaited(c.load());
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await c.select(WorkspaceDomain.beauty);
    expect(jsonDecode(store.values[WorkspaceController.storeKey]!)['choice'], WorkspaceDomain.beauty.id);
  });

  test('a late membership opens when the default domain refused', () async {
    home.result = MembershipResult.notMember;
    final slow = HangingProbe();
    final c = WorkspaceController(
        modules: [module(WorkspaceDomain.homeServices, home), module(WorkspaceDomain.beauty, slow)], store: store, grace: Duration.zero);
    final loading = c.load();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.unchecked, isTrue);
    expect(c.current.domain, WorkspaceDomain.homeServices);
    slow.answer.complete(member);
    await loading;
    expect(c.current.domain, WorkspaceDomain.beauty);
    expect(c.unchecked, isFalse);
  });

  testWidgets('the default workspace stays usable under the retry banner', (t) async {
    home.result = MembershipResult.notMember;
    beauty.result = MembershipResult.unknown;
    final c = controller();
    await t.pumpWidget(MaterialApp(home: WorkspaceHost(controller: c, onSignOut: () {})));
    await t.pumpAndSettle();
    expect(find.text('open home_services'), findsOneWidget);
    expect(find.byKey(const Key('workspace-unavailable')), findsOneWidget);
    beauty.result = member;
    await t.tap(find.byKey(const Key('workspace-retry')));
    await t.pumpAndSettle();
    expect(find.text('open beauty'), findsOneWidget);
    expect(find.byKey(const Key('workspace-unavailable')), findsNothing);
  });

  test('an unanswered default domain stays open', () async {
    home.result = MembershipResult.unknown;
    beauty.result = MembershipResult.notMember;
    final c = controller();
    await c.load();
    expect(c.current.domain, WorkspaceDomain.homeServices);
    expect(c.canSwitch, isFalse);
  });

  test('a single configured domain is never probed and reset forgets the choice', () async {
    final c = WorkspaceController(modules: [module(WorkspaceDomain.homeServices, FakeProbe(MembershipResult.notMember))], store: store);
    await c.load();
    expect(c.status, WorkspaceStatus.ready);
    expect(store.values, isEmpty);
    final two = controller();
    await two.load();
    await two.reset();
    expect(store.values, isEmpty);
    expect(two.canSwitch, isFalse);
  });

  testWidgets('the sheet switches the module', (t) async {
    final c = controller();
    await t.pumpWidget(MaterialApp(home: WorkspaceHost(controller: c, onSignOut: () {})));
    await t.pumpAndSettle();
    expect(find.text('open home_services'), findsOneWidget);
    await t.tap(find.byKey(const Key('switch')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('workspace-beauty')));
    await t.tap(find.byKey(const Key('workspace-apply')));
    await t.pumpAndSettle();
    expect(find.text('open beauty'), findsOneWidget);
  });
}
