import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_identity/zangar_identity.dart' show SecureStore;
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import '../shell/splash.dart';
import 'invite.dart';
import 'kit.dart';

/// Everything the app needs to offer the Beauty workspace; null in builds without `ZANGAR_BEAUTY_URL`.
class BeautyWorkspace {
  BeautyWorkspace({
    required this.api,
    required this.pushApi,
    required this.probe,
    required this.homeServicesProbe,
    required this.store,
  });

  factory BeautyWorkspace.http({
    required String beautyUrl,
    required String homeServicesUrl,
    required BeautySend send,
    required SecureStore store,
  }) => BeautyWorkspace(
    api: BeautyProApi(baseUrl: beautyUrl, send: send),
    pushApi: PushApi(baseUrl: beautyUrl, send: send),
    probe: ProMeProbe(url: Uri.parse('$beautyUrl/api/v1/pro/me'), send: send),
    homeServicesProbe: ProMeProbe(url: Uri.parse('$homeServicesUrl/api/v1/pro/me'), send: send),
    store: SecureWorkspaceStore(store),
  );

  final BeautyProApi api;

  /// The Beauty backend's own device registry and notification preference.
  final PushApi pushApi;
  final MembershipProbe probe;
  final MembershipProbe homeServicesProbe;
  final WorkspaceStore store;

  /// Whether the last answer of Beauty was «a specialist of this domain».
  bool isSpecialist = false;

  /// Bumped by a foreground Beauty push, app resume and the poll timer.
  final changes = BeautyChanges();

  /// Called at sign-out: nothing of the previous account stays in memory.
  void forget() {
    isSpecialist = false;
    api.forgetClients();
  }
}

/// `GET /pro/me`: 200 is a specialist of the domain (the workspace is named after the company), 403
/// `not_a_specialist` is not, anything else is no answer.
class ProMeProbe implements MembershipProbe {
  ProMeProbe({required this.url, required this.send, this.timeout = const Duration(seconds: 20)});
  final Uri url;
  final WorkspaceSend send;
  final Duration timeout;

  @override
  Future<MembershipResult> check() async {
    try {
      final response = await send(() => http.Request('GET', url)..headers['Accept'] = 'application/json')
          .timeout(timeout);
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map) return MembershipResult.unknown;
      if (response.statusCode == 200) return MembershipResult(Membership.member, name: body['partnerName'] as String?);
      // A switched-off direction has no specialists to offer: hide it instead of holding the app on a retry.
      final code = response.statusCode == 403 ? body['code'] : null;
      if (code == 'not_a_specialist' || code == 'feature_disabled') return MembershipResult.notMember;
      return MembershipResult.unknown;
    } on Object {
      return MembershipResult.unknown;
    }
  }
}

class SecureWorkspaceStore implements WorkspaceStore {
  const SecureWorkspaceStore(this.store);
  final SecureStore store;

  @override
  Future<String?> read(String key) => store.read(key);
  @override
  Future<void> write(String key, String value) => store.write(key, value);
  @override
  Future<void> delete(String key) => store.delete(key);
}

/// Remembers what Beauty last answered, for sign-out of push.
class _Member implements MembershipProbe {
  _Member(this.beauty);
  final BeautyWorkspace beauty;

  @override
  Future<MembershipResult> check() async {
    final result = await beauty.probe.check();
    if (result.membership != Membership.unknown) beauty.isSpecialist = result.membership == Membership.member;
    return result;
  }
}

/// Reports whether Home Services has definitely said "not a specialist" in the running check.
class _Watched implements MembershipProbe {
  _Watched(this.inner);
  final MembershipProbe inner;
  final refused = ValueNotifier(false);

  @override
  Future<MembershipResult> check() async {
    refused.value = false;
    final result = await inner.check();
    refused.value = result.membership == Membership.notMember;
    return result;
  }
}

/// The signed-in home with two domains. A specialist of Home Services must neither see a difference nor wait for
/// Beauty: while the memberships are unknown the Home Services shell itself is shown (the same element is kept when it
/// becomes the chosen workspace), and only a definite "not a Home Services specialist" replaces it with the splash.
class ProWorkspaces {
  ProWorkspaces({required BeautyWorkspace beauty, required this._home, required WidgetBuilder beautyShell})
    : _beauty = beauty,
      _watched = _Watched(beauty.homeServicesProbe) {
    controller = WorkspaceController(
      store: beauty.store,
      modules: [
        WorkspaceModule(domain: WorkspaceDomain.homeServices, probe: _watched, builder: (_) => _kept()),
        WorkspaceModule(domain: WorkspaceDomain.beauty, probe: _Member(beauty), builder: beautyShell),
      ],
    );
  }

  final Widget Function() _home;
  final BeautyWorkspace _beauty;
  final _Watched _watched;
  final _homeKey = GlobalKey();
  late final WorkspaceController controller;

  Widget _kept() => KeyedSubtree(key: _homeKey, child: _home());

  Widget build(VoidCallback onSignOut) => BeautyInviteScope(
    api: _beauty.api,
    isSpecialist: () => _beauty.isSpecialist,
    onJoined: controller.refresh,
    child: WorkspaceHost(
      controller: controller,
      onSignOut: onSignOut,
      loading: (_) => ValueListenableBuilder<bool>(
        valueListenable: _watched.refused,
        builder: (context, refused, _) => refused ? const SplashScreen() : _kept(),
      ),
    ),
  );

  void dispose() => controller.dispose();
}
