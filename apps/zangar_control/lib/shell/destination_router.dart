import 'package:material_ui/material_ui.dart';

import '../applications/applications_api.dart';
import '../applications/applications_screen.dart';
import '../disputes/disputes_api.dart';
import '../orders/orders_api.dart';
import '../support/support_api.dart';
import '../ui/dispute_screen.dart';
import '../ui/orders_screen.dart';
import '../ui/support_queue_screen.dart';
import 'control_destination.dart';

/// Resolves a [ControlDestination] to a route by loading the target fresh from the server (so the operator's own access
/// applies: a 403/404/offline answer simply yields null). Home and unknown targets yield null: the console stays put.
class DestinationRouter {
  const DestinationRouter({
    required this.disputes,
    required this.support,
    this.orders,
    this.applications,
  });
  final DisputesApi disputes;
  final SupportApi support;
  final ControlOrdersApi? orders;
  final ApplicationsApi? applications;

  /// Route name of a destination; used to avoid stacking the same target twice.
  static String keyOf(ControlDestination d) =>
      'dest:${d.kind.name}:${d.byBooking ? 'b:' : ''}${d.id ?? ''}';

  /// True when the topmost route of [nav] already shows [d].
  static bool isOnTop(NavigatorState nav, ControlDestination d) {
    String? top;
    nav.popUntil((r) {
      top = r.settings.name;
      return true;
    });
    return top == keyOf(d);
  }

  Future<Route<void>?> resolve(ControlDestination d) async {
    try {
      switch (d.kind) {
        case ControlDestinationKind.home:
          return null;
        case ControlDestinationKind.dispute:
          final id = d.id;
          if (id == null) return null;
          final found = (await disputes.list())
              .where((x) => d.byBooking ? x.bookingId == id : x.id == id)
              .firstOrNull;
          return found == null
              ? null
              : MaterialPageRoute<void>(
                  settings: RouteSettings(name: keyOf(d)),
                  builder: (_) => DisputeScreen(dispute: found, api: disputes),
                );
        case ControlDestinationKind.order:
          final api = orders;
          final id = d.id;
          if (api == null || id == null) return null;
          final found = (await api.list()).where((x) => x.id == id).firstOrNull;
          return found == null
              ? null
              : MaterialPageRoute<void>(
                  settings: RouteSettings(name: keyOf(d)),
                  builder: (_) => OrderDetailScreen(order: found, api: api),
                );
        case ControlDestinationKind.application:
          final api = applications;
          final id = d.id;
          return api == null || id == null
              ? null
              : MaterialPageRoute<void>(
                  settings: RouteSettings(name: keyOf(d)),
                  builder: (_) => ApplicationDetailsScreen(api: api, id: id),
                );
        case ControlDestinationKind.support:
          return MaterialPageRoute<void>(
            settings: RouteSettings(name: keyOf(d)),
            builder: (_) => SupportQueueScreen(api: support),
          );
      }
    } on Object {
      return null;
    }
  }
}

/// Remembers one destination (kind + id only, in memory) while the operator is signed out or the session expired,
/// and hands it back once after the next sign-in.
class PendingDestination {
  ControlDestination? _value;
  void remember(ControlDestination d) =>
      _value = d.kind == ControlDestinationKind.home ? null : d;
  ControlDestination? take() {
    final v = _value;
    _value = null;
    return v;
  }

  bool get hasValue => _value != null;
}
