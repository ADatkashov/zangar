import 'package:flutter/foundation.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_identity/zangar_identity.dart' show SecureStore;
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import '../onboarding/onboarding_api.dart';
import '../orders/orders_api.dart' show AuthorizedSend;

/// Everything the app needs to offer the Beauty workspace; null in builds without `ZANGAR_BEAUTY_URL`.
class BeautyWorkspace {
  BeautyWorkspace({required this.api, required this.probe, required this.homeServicesProbe, required this.store, this.push});

  /// Registration of this phone with Beauty; null without push.
  final PushService? push;

  /// The appointment a tapped salon notification asks to open ('' for the feed), until the cabinet takes it.
  final opening = ValueNotifier<String?>(null);

  /// True when the notification is Beauty's; its target is then kept in [opening].
  bool claim(PushMessage message) {
    if (message.domain != 'beauty') return false;
    opening.value = message.targetId ?? '';
    return true;
  }

  factory BeautyWorkspace.http({
    required String beautyUrl,
    required String homeServicesUrl,
    required AuthorizedSend send,
    required SecureStore store,
    required OnboardingApi onboarding,
    PushService? push,
  }) =>
      BeautyWorkspace(
        api: BeautyApi(baseUrl: beautyUrl, send: send),
        probe: HttpMembershipProbe(url: Uri.parse('$beautyUrl/api/v1/partner/me'), send: send),
        homeServicesProbe: HomeServicesProbe(
          access: HttpMembershipProbe(url: Uri.parse('$homeServicesUrl/api/v1/partner/access'), send: send),
          onboarding: onboarding,
        ),
        store: SecureWorkspaceStore(store),
        push: push,
      );

  final BeautyApi api;
  final MembershipProbe probe;
  final MembershipProbe homeServicesProbe;
  final WorkspaceStore store;
}

/// A company that is still being onboarded is a Home Services workspace too.
class HomeServicesProbe implements MembershipProbe {
  const HomeServicesProbe({required this.access, required this.onboarding});
  final MembershipProbe access;
  final OnboardingApi onboarding;

  @override
  Future<MembershipResult> check() async {
    final result = await access.check();
    if (result.membership != Membership.notMember) return result;
    try {
      final application = await onboarding.load().timeout(const Duration(seconds: 20));
      final started = application['id'] != null || application['representative'] != null || application['status'] == 'ACTIVE';
      return started ? const MembershipResult(Membership.member) : result;
    } on OnboardingException catch (e) {
      return e.code == 'forbidden' ? result : MembershipResult.unknown;
    } on Exception {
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
