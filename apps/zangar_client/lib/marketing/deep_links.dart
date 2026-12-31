import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_device/zangar_device.dart';
import 'package:zangar_identity/zangar_identity.dart' show IdentityApp;

import '../booking/http_backend.dart' show HttpBackend;
import '../checkout/scope.dart' show HomeNavigation;
import '../service_details/service_details_screen.dart';
import '../ui/route_guard.dart';
import '../ui/strings.dart';
import '../verticals/vertical_module.dart';
import '../verticals/verticals_api.dart' show Vertical;

/// Null when the running backend is not the real one: deep links are then ignored.
DeepLinkApi? deepLinkApiFrom(Object api) =>
    api is HttpBackend ? DeepLinkApi(baseUrl: api.baseUrl, send: api.send, timeout: api.timeout) : null;

/// Follows one deep link: resolves the code, counts the open, shows the screen it names and reports the source of a signed-in
/// customer. A guest's source is kept in memory and reported after sign-in; nothing is stored on the device.
class DeepLinkOpener {
  DeepLinkOpener({required this.api, required this.navigator, required this.verticals, required this.signedIn, required this.leaveRootScreens});

  /// The custom scheme of this app, the same one its sign-in callback uses.
  String get scheme => IdentityApp.client.redirectScheme;

  final DeepLinkApi? api;
  final GlobalKey<NavigatorState> navigator;
  final VerticalRegistry verticals;
  final bool Function() signedIn;

  /// Closes a root-level page that covers the shell (the logged-out screen).
  final VoidCallback leaveRootScreens;

  DeepLinkTarget? _unattributed;

  Future<void> open(String code) async {
    final api = this.api;
    if (api == null) return;
    final link = await api.resolve(code);
    final nav = navigator.currentState;
    if (link == null || nav == null || !nav.mounted) return;
    final platform = switch (defaultTargetPlatform) { TargetPlatform.android => 'android', TargetPlatform.iOS => 'ios', _ => null };
    if (platform != null) unawaited(api.reportOpen(link.code, platform));
    _unattributed = link;
    signedInNow();
    _show(nav, link);
  }

  /// Called when a session starts: reports the source of the link a guest arrived by.
  void signedInNow() {
    final link = _unattributed;
    if (link == null || !signedIn()) return;
    _unattributed = null;
    unawaited(api?.attribute(link));
  }

  void _show(NavigatorState nav, DeepLinkTarget link) {
    if (link.target == 'partner_signup') {
      // Partners sign up in ZANGAR Business; this app only says so.
      ScaffoldMessenger.maybeOf(nav.context)?.showSnackBar(SnackBar(content: Text(Strings.of(nav.context)['mktLinkBusiness'])));
      return;
    }
    if (link.vertical != Vertical.homeServices) {
      // Another direction has no addressable screens yet: its catalog, when this build ships it.
      final module = verticals.modules.where((m) => m.code == link.vertical && m.available).firstOrNull;
      module?.openCatalog(nav.context);
      return;
    }
    final ref = link.targetRef;
    switch (link.target) {
      case 'service' when ref != null:
        leaveRootScreens();
        pushOnce(nav, 'link:service:$ref', (_) => ServiceDetailsScreen(serviceId: ref, city: link.city));
      case 'category' when ref != null:
        _toShell(nav);
        HomeNavigation.openCatalog.value = ref;
      case 'home' || 'promo': // there is no promo screen: the offers are on Home
        _toShell(nav);
        HomeNavigation.requestHome();
      // A target this version does not know: the app just opens.
    }
  }

  void _toShell(NavigatorState nav) {
    leaveRootScreens();
    nav.popUntil((r) => r.isFirst);
  }
}
