import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../shell/control_domain.dart';
import '../shell/control_section.dart';
import 'beauty_analytics_screen.dart';
import 'beauty_appointments_screen.dart';
import 'beauty_blocked_clients_screen.dart';
import 'beauty_categories_screen.dart';
import 'beauty_cities.dart';
import 'beauty_kit.dart';
import 'beauty_operators_screen.dart';
import 'beauty_overview_screen.dart';
import 'beauty_reviews_screen.dart';
import 'beauty_salons_screen.dart';
import 'beauty_theme.dart';

/// The Beauty direction of the console. Its operators, roles and permissions are Beauty's own (`/control/me` of the
/// Beauty service); a section is shown only when the signed-in operator may read it.
class BeautyDomain extends ControlDomain {
  BeautyDomain(this.api, {this.cities});

  final BeautyControlApi api;
  final BeautyCities? cities;
  BeautyOperatorMe? me;
  BeautyException? error;
  int _generation = 0;

  @override
  String get id => 'beauty';

  @override
  String get nameKey => 'domainBeauty';

  @override
  IconData get icon => Icons.content_cut;

  @override
  List<ControlSection> get primaryMobile => const [
        ControlSection.overview,
        ControlSection.orders,
        ControlSection.reviews,
        ControlSection.business,
      ];

  bool can(String permission) => me?.permissions.contains(permission) ?? false;

  /// Hidden without a Beauty role and when this build or BFF has no Beauty service (404). Any other failure keeps the
  /// direction visible, so an outage reads as an outage and Home Services keeps working.
  @override
  bool get available => (me?.permissions.isNotEmpty ?? false) || (error != null && error!.code != 'http_404');

  @override
  Future<void> load() async {
    final generation = ++_generation;
    error = null;
    BeautyOperatorMe? loaded;
    BeautyException? failure;
    try {
      loaded = await api.me();
    } on BeautyException catch (e) {
      failure = e;
    }
    if (generation != _generation) return;
    me = loaded;
    error = failure;
    notifyListeners();
  }

  @override
  void reset() {
    _generation++;
    me = null;
    error = null;
    notifyListeners();
  }

  @override
  bool covers(ControlSection section) {
    if (me == null) return error != null && section == ControlSection.overview;
    return switch (section) {
      ControlSection.overview || ControlSection.analytics => can(BeautyPerm.analyticsRead),
      ControlSection.business || ControlSection.orders || ControlSection.reviews => can(BeautyPerm.ordersRead),
      ControlSection.catalog => me!.permissions.isNotEmpty,
      // The list and both actions need the same permission on the server.
      ControlSection.clients => can(BeautyPerm.clientsBlock),
      ControlSection.admins => can(BeautyPerm.adminsManage) || can(BeautyPerm.auditRead),
      _ => false,
    };
  }

  @override
  String labelKey(ControlSection section) => switch (section) {
        ControlSection.overview => 'beautyNavOverview',
        ControlSection.orders => 'beautyNavOrders',
        ControlSection.business => 'beautySalons',
        ControlSection.catalog => 'beautyNavCatalog',
        ControlSection.admins => 'beautyNavAdmins',
        _ => section.labelKey,
      };

  @override
  String titleKey(ControlSection section) => switch (section) {
        ControlSection.overview => 'appName',
        ControlSection.orders => 'beautyNavAppointments',
        _ => labelKey(section),
      };

  @override
  Widget body(ControlSection section, {required ValueChanged<ControlSection> go}) =>
      BeautyTheme(child: _page(section, go));

  Widget _page(ControlSection section, ValueChanged<ControlSection> go) {
    if (me == null) {
      return ListenableBuilder(
        listenable: this,
        builder: (context, _) => BeautyFailure(error: error ?? const BeautyException('offline', offline: true), onRetry: load),
      );
    }
    return switch (section) {
      ControlSection.overview => BeautyOverviewScreen(
          key: const Key('beauty-overview'),
          api: api,
          go: go,
          canReadOrders: can(BeautyPerm.ordersRead),
          canSeeAdmins: covers(ControlSection.admins),
        ),
      ControlSection.business => BeautySalonsScreen(
          key: const Key('beauty-salons'),
          api: api,
          cities: cities,
          canModerate: can(BeautyPerm.catalogWrite),
          canAudit: can(BeautyPerm.auditRead),
        ),
      ControlSection.analytics => BeautyAnalyticsScreen(key: const Key('beauty-analytics'), api: api, cities: cities),
      ControlSection.orders => BeautyAppointmentsScreen(key: const Key('beauty-appointments'), api: api),
      ControlSection.reviews => BeautyReviewsScreen(
          key: const Key('beauty-reviews'),
          api: api,
          canPublish: can(BeautyPerm.catalogWrite),
        ),
      ControlSection.clients => BeautyBlockedClientsScreen(key: const Key('beauty-blocked-clients'), api: api),
      ControlSection.catalog => BeautyCategoriesScreen(key: const Key('beauty-categories'), api: api),
      ControlSection.admins => BeautyOperatorsScreen(
          key: const Key('beauty-operators'),
          api: api,
          selfSubject: me!.subject,
          canManage: can(BeautyPerm.adminsManage),
          canAudit: can(BeautyPerm.auditRead),
        ),
      _ => const SizedBox.shrink(),
    };
  }
}
