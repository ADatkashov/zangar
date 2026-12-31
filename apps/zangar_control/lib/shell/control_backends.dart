import 'package:material_ui/material_ui.dart';

import '../catalog/catalog_api.dart';
import '../orders/orders_page_api.dart';
import '../restrictions/restrictions_api.dart';
import '../reviews/review_insights_api.dart';
import '../security_trust/trust_api.dart';
import '../specialists/specialist_profile_api.dart';
import '../specialists/specialist_requests_api.dart';
import '../verification/verification_api.dart';

/// Backend clients of the specialists, reviews and orders screens that the section widgets look up from the tree, so the
/// shell constructor stays untouched. Every client is optional: a screen without its client keeps its previous behaviour.
/// Routes pushed on the root navigator are not below this widget: the screen that pushes them passes the client down.
class ControlBackends extends InheritedWidget {
  const ControlBackends({
    super.key,
    required super.child,
    this.ordersPage,
    this.specialistRequests,
    this.specialistProfile,
    this.reviewInsights,
    this.catalog,
    this.trust,
    this.restrictions,
    this.verification,
  });

  /// Paged and filtered order list (slots 036-038).
  final OrdersPageApi? ordersPage;

  /// Connection requests and specialist services (slots 027, 032).
  final SpecialistRequestsApi? specialistRequests;

  /// Specialist profile with counters, documents, edit and activation (slot 028).
  final SpecialistProfileApi? specialistProfile;

  /// Review complaints, replies and rating analytics (slots 079, 080).
  final ReviewInsightsApi? reviewInsights;

  /// Cities and services for the order filters.
  final CatalogApi? catalog;

  /// Security & Trust section; without it (or without SECURITY_READ) the section is not listed.
  final TrustApi? trust;

  /// Restrictions and appeals; listed only for operators who may restrict clients or specialists.
  final RestrictionsApi? restrictions;
  /// Verification tab of Security & Trust.
  final VerificationApi? verification;

  static ControlBackends? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ControlBackends>();

  @override
  bool updateShouldNotify(ControlBackends old) =>
      ordersPage != old.ordersPage ||
      specialistRequests != old.specialistRequests ||
      specialistProfile != old.specialistProfile ||
      reviewInsights != old.reviewInsights ||
      catalog != old.catalog ||
      trust != old.trust ||
      restrictions != old.restrictions ||
      verification != old.verification;
}
