import 'package:flutter/foundation.dart';

import '../clients/client_directory_api.dart';
import '../clients/client_link.dart';
import 'admin_api.dart';

/// Permission codes of `GET /control/me` (ADR-016). The server enforces every call; the app only hides what the
/// operator cannot use, so no control is ever shown dead.
abstract final class Perm {
  static const adminsManage = 'ADMINS_MANAGE';
  static const auditRead = 'AUDIT_READ';
  static const clientsRead = 'CLIENTS_READ';
  static const clientsAddressesRead = 'CLIENTS_ADDRESSES_READ';
  static const clientsBlock = 'CLIENTS_BLOCK';
  static const catalogWrite = 'CATALOG_WRITE';
  static const partnersManage = 'PARTNERS_MANAGE';
  static const analyticsRead = 'ANALYTICS_READ';
  static const ordersRead = 'ORDERS_READ';
  static const disputesResolve = 'DISPUTES_RESOLVE';
  static const financeRead = 'FINANCE_READ';
  static const financeWrite = 'FINANCE_WRITE';
  static const chatReview = 'CHAT_REVIEW';
  static const marketingRead = 'MARKETING_READ';
  static const marketingWrite = 'MARKETING_WRITE';
  static const marketingApprove = 'MARKETING_APPROVE';
  static const marketingBudget = 'MARKETING_BUDGET';
  static const marketingSpendConfirm = 'MARKETING_SPEND_CONFIRM';
  static const partnerLeads = 'PARTNER_LEADS';
}

/// The signed-in operator's role and permissions, loaded once after sign-in. Until loaded (or when the call fails)
/// nothing guarded is shown.
class ControlAccess extends ChangeNotifier {
  ControlAccess({this.admin, this.directory})
    : clientLink = directory == null ? null : ClientDirectoryLink(directory);

  final AdminApi? admin;
  final ClientDirectoryApi? directory;
  final ClientDirectoryLink? clientLink;

  OperatorMe? me;
  Object? error;
  bool loading = false;
  int _generation = 0;

  bool can(String permission) => me?.permissions.contains(permission) ?? false;

  bool get showAdmins =>
      admin != null && (can(Perm.adminsManage) || can(Perm.auditRead));

  /// Catalog and geography editing. Screens built without [ControlAccess] (tests, legacy wiring) stay editable; the server
  /// still enforces the base `control` role on every write.
  static bool canEditCatalog(ControlAccess? access) =>
      access == null || access.can(Perm.catalogWrite);

  /// The client directory link (card, block) only when the operator may read clients.
  ClientDirectoryLink? get clients => can(Perm.clientsRead) ? clientLink : null;

  Future<void> load() async {
    final api = admin;
    if (api == null) return;
    final generation = ++_generation;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await api.me();
      if (generation != _generation) return;
      me = result;
    } on Object catch (e) {
      if (generation != _generation) return;
      me = null;
      error = e;
    }
    loading = false;
    notifyListeners();
  }

  /// Forget the operator (sign-out): a new sign-in must not inherit the previous account's sections.
  void reset() {
    _generation++;
    me = null;
    error = null;
    loading = false;
    clientLink?.reset();
    notifyListeners();
  }
}
