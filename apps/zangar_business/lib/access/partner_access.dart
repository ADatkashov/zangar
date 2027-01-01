import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../orders/orders_api.dart' show AuthorizedSend;

/// What the caller's company role may do (`GET /partner/access`, ADR 015). The app only hides or disables controls from this;
/// the server still enforces every call (403 `insufficient_role`).
class PartnerPermissions {
  const PartnerPermissions(this.role, this._names, {this.known = true});

  /// Everything allowed: used while the answer is unknown, in hosts without the endpoint and in tests. The server stays the authority.
  static const open = PartnerPermissions('', <String>{}, known: false);

  final String role;
  final Set<String> _names;

  /// False when the permissions were never loaded (all controls stay visible, the server refuses what the role cannot do).
  final bool known;

  bool allows(String permission) => !known || _names.contains(permission);

  /// Offers: create, edit, activate/deactivate, archive/restore, extras.
  bool get canWriteOffers => allows('OFFERS_WRITE');

  /// Orders: confirm, decline, assign, reschedule, cancel (OWNER and MANAGER).
  bool get canDecideOrders => allows('BOOKINGS_WRITE');

  /// Job-site edits (stages, comment, estimate revision): OWNER and MANAGER any, STAFF their assigned ones; VIEWER none.
  bool get canWriteJob => allows('BOOKINGS_WRITE') || allows('BOOKINGS_WRITE_ASSIGNED');

  bool get canComplete => allows('BOOKINGS_COMPLETE');
  bool get canSeeFinance => allows('FINANCE_READ');

  /// Payments are an OWNER/MANAGER matter (confirm, reject, returns, history, settings view); STAFF and
  /// VIEWER never see these controls. A specialist confirms in ZANGAR Pro, not here.
  bool get canHandlePayments => !known || role == 'OWNER' || role == 'MANAGER';
  /// Complaints about customer reviews (server permission DISPUTES_WRITE: OWNER and MANAGER).
  bool get canComplainAboutReviews => allows('DISPUTES_WRITE');

  /// Company profile (OWNER only).
  bool get canEditProfile => allows('PROFILE_WRITE');

  /// Reading weekly hours and days off (every company role).
  bool get canReadSchedule => allows('SCHEDULE_READ');

  /// Specialists, their invitations and company or personal weekly hours (OWNER and MANAGER).
  bool get canWriteSchedule => allows('SCHEDULE_WRITE');

  /// Messages and photos in a dispute (OWNER and MANAGER).
  bool get canReplyDisputes => allows('DISPUTES_WRITE');

  /// Opening a dispute on an order in progress (the same server permission).
  bool get canOpenDisputes => allows('DISPUTES_WRITE');

  bool get canReadAllBookings => allows('BOOKINGS_READ_ALL');
}

abstract interface class PartnerAccessApi {
  /// The caller's permissions, or null when they cannot be read (the UI then stays open and the server decides).
  Future<PartnerPermissions?> load();
}

class HttpPartnerAccessApi implements PartnerAccessApi {
  HttpPartnerAccessApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 15)});
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  @override
  Future<PartnerPermissions?> load() async {
    try {
      final res = await send(() => http.Request('GET', Uri.parse('$baseUrl/api/v1/partner/access'))..headers['Accept'] = 'application/json')
          .timeout(timeout);
      if (res.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j is! Map || j['permissions'] is! List) return null;
      return PartnerPermissions((j['role'] as String?) ?? '', {for (final p in j['permissions'] as List) p.toString()});
    } catch (_) {
      return null;
    }
  }
}

/// Provides the loaded [PartnerPermissions] to every screen below it (placed above the Navigator so pushed routes see it); without a scope [PartnerPermissions.open] applies.
class PartnerAccessScope extends InheritedWidget {
  const PartnerAccessScope({super.key, required this.permissions, required super.child});
  final PartnerPermissions permissions;

  static PartnerPermissions of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PartnerAccessScope>()?.permissions ?? PartnerPermissions.open;

  @override
  bool updateShouldNotify(PartnerAccessScope old) => old.permissions != permissions;
}
