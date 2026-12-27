import 'package:flutter/widgets.dart' show RouteSettings;
import 'package:zangar_push/zangar_push.dart';

enum ControlDestinationKind { home, dispute, order, application, support }

/// A place in the console addressed by kind and id only (never by data): parsed from a push payload or a
/// `/control/...` link and resolved fresh from the server, so the operator's own access always applies.
class ControlDestination {
  const ControlDestination(this.kind, [this.id, this.byBooking = false]);

  static const home = ControlDestination(ControlDestinationKind.home);

  final ControlDestinationKind kind;

  /// Dispute/application id, or the booking id for orders (and for disputes found by booking).
  final String? id;

  /// True when [id] is a booking id and the dispute is looked up by booking.
  final bool byBooking;

  static final _safeId = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
  static String? _clean(String? v) =>
      v != null && _safeId.hasMatch(v) ? v : null;

  /// Route name of this destination; screens and the router share it so the same target is not stacked twice.
  String get routeName => 'dest:${kind.name}:${byBooking ? 'b:' : ''}${id ?? ''}';

  /// Settings of an order detail route, named like the matching deep link / push destination.
  static RouteSettings orderRoute(String orderId) =>
      RouteSettings(name: ControlDestination(ControlDestinationKind.order, orderId).routeName);

  /// Unknown or malformed payloads yield [home]; never throws.
  static ControlDestination fromPush(PushMessage m) {
    switch (m.action) {
      case 'dispute_opened' || 'dispute_message' || 'sla_dispute':
        final id = _clean(m.targetId);
        if (id != null) {
          return ControlDestination(ControlDestinationKind.dispute, id);
        }
        final booking = _clean(m.bookingId);
        return booking == null
            ? home
            : ControlDestination(ControlDestinationKind.dispute, booking, true);
      case 'problem_reported' || 'sla_unassigned':
        final id = _clean(m.bookingId);
        return id == null
            ? home
            : ControlDestination(ControlDestinationKind.order, id);
      case 'application_submitted':
        final id = _clean(m.targetId);
        return id == null
            ? home
            : ControlDestination(ControlDestinationKind.application, id);
      case 'support_message':
        return const ControlDestination(ControlDestinationKind.support);
      default:
        return home;
    }
  }

  /// `/control/orders/<id>`, `/control/disputes/<id>`, `/control/applications/<id>`, `/control/support`
  /// (the `/control` prefix is optional).
  static ControlDestination fromUri(Uri uri) {
    var seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (seg.isNotEmpty && seg.first == 'control') seg = seg.sublist(1);
    if (seg.isEmpty) return home;
    final id = seg.length >= 2 ? _clean(seg[1]) : null;
    return switch (seg.first) {
      'orders' when id != null => ControlDestination(
        ControlDestinationKind.order,
        id,
      ),
      'disputes' when id != null => ControlDestination(
        ControlDestinationKind.dispute,
        id,
      ),
      'applications' when id != null => ControlDestination(
        ControlDestinationKind.application,
        id,
      ),
      'support' => const ControlDestination(ControlDestinationKind.support),
      _ => home,
    };
  }

  /// A link delivered by the OS (`didPushRouteInformation`): `https://<verified host>/control/...` (host verification is the
  /// OS's job via Android App Links / iOS Universal Links), `zangar-control://open/control/...`, or a bare path (web).
  /// Anything else — notably the OIDC callback `zangar-control://callback?...` — is [home], i.e. ignored here.
  static ControlDestination fromLink(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'https') return fromUri(uri);
    if (scheme.isEmpty) return fromUri(uri);
    if (scheme == 'zangar-control' && uri.host == 'open') return fromUri(uri);
    return home;
  }

  @override
  bool operator ==(Object other) =>
      other is ControlDestination &&
      other.kind == kind &&
      other.id == id &&
      other.byBooking == byBooking;
  @override
  int get hashCode => Object.hash(kind, id, byBooking);
  @override
  String toString() => 'ControlDestination($kind, $id)';
}
