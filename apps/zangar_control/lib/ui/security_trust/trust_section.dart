import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../catalog/catalog_api.dart';
import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_models.dart';
import '../../verification/verification_api.dart';
import '../admins/admin_parts.dart';
import '../section_layout.dart';
import 'trust_access.dart';
import 'trust_dashboard.dart';
import 'trust_events.dart';
import 'trust_fraud.dart';
import 'trust_incidents.dart';
import 'trust_policies.dart';
import 'trust_rules.dart';
import 'trust_strings.dart';
import 'verification_view.dart';

enum _Tab { dashboard, events, incidents, fraud, rules, policies, roles, deletions, verification }

/// Security & Trust: shown to operators with SECURITY_READ; changes are offered only with SECURITY_MANAGE.
class TrustSection extends StatefulWidget {
  const TrustSection({super.key, required this.api, required this.access, this.catalog, this.verification});
  final TrustApi api;
  final ControlAccess access;

  /// Verification queue; its tab also needs VERIFICATION_READ.
  final VerificationApi? verification;

  /// Localized city names; without it the city code of the server is shown.
  final CatalogApi? catalog;

  @override
  State<TrustSection> createState() => _TrustSectionState();
}

class _TrustSectionState extends State<TrustSection> {
  _Tab _tab = _Tab.dashboard;
  Map<String, String> _cities = const {};
  String? _citiesLang;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = TrustStrings.of(context).lang;
    if (lang == _citiesLang) return;
    _citiesLang = lang;
    _loadCities(lang);
  }

  Future<void> _loadCities(String lang) async {
    try {
      final cities = await widget.catalog?.cities(lang) ?? const [];
      if (mounted) setState(() => _cities = {for (final c in cities) c.slug: c.name});
    } on Object {
      // Names are optional: the city code stays visible.
    }
  }

  String _cityName(String slug) => _cities[slug] ?? slug;

  /// Names come from the administrators list, which needs ADMINS_MANAGE; otherwise only «me» can be chosen.
  Future<Map<String, String>> _assignees() async {
    final admin = widget.access.admin;
    if (admin == null || !widget.access.can(Perm.adminsManage)) return const {};
    try {
      // Only this role holds SECURITY_MANAGE; the server checks the chosen operator again.
      final page = await admin.list(role: 'super_admin', active: true, limit: 100);
      return {for (final o in page.items) o.subject: o.displayName};
    } on Object {
      return const {};
    }
  }

  Widget _body(bool canManage) => switch (_tab) {
    _Tab.dashboard => TrustDashboard(api: widget.api, cityName: _cityName),
    _Tab.events => TrustEventsView(api: widget.api, cityName: _cityName),
    _Tab.incidents => TrustIncidentsView(api: widget.api, canManage: canManage, assignees: _assignees),
    _Tab.fraud => TrustFraudView(api: widget.api, canManage: canManage),
    _Tab.rules => TrustRulesView(api: widget.api, canManage: canManage),
    _Tab.policies => TrustPoliciesView(api: widget.api, canManage: canManage, operator: widget.access.me?.subject),
    _Tab.roles => TrustRolesView(api: widget.api),
    _Tab.deletions => TrustDeletionsView(api: widget.api),
    _Tab.verification => VerificationView(api: widget.verification!, canManage: widget.access.can('VERIFICATION_MANAGE')),
  };

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    if (!widget.access.can(TrustPerm.read)) {
      return ZStateView(
        key: const Key('load-forbidden'),
        icon: Icons.lock_outline,
        title: s['forbiddenTitle'],
        message: s['forbiddenBody'],
      );
    }
    final labels = {
      _Tab.dashboard: s['tabDashboard'],
      _Tab.events: s['tabEvents'],
      _Tab.incidents: s['tabIncidents'],
      _Tab.fraud: s['tabFraud'],
      _Tab.rules: s['tabRules'],
      _Tab.policies: s['tabPolicies'],
      _Tab.roles: s['tabRoles'],
      _Tab.deletions: s['tabDeletions'],
      _Tab.verification: s['v.tab'],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: s['title'], subtitle: s['subtitle']),
        ScrollableTabs(
          children: [
            for (final tab in _Tab.values)
              if (tab != _Tab.verification || (widget.verification != null && widget.access.can('VERIFICATION_READ')))
              KeyedSubtree(
                key: Key('trust-tab-${tab.name}'),
                child: TopTab(label: labels[tab]!, selected: tab == _tab, onTap: () => setState(() => _tab = tab)),
              ),
          ],
        ),
        const Divider(height: 1),
        Expanded(child: _body(widget.access.can(TrustPerm.manage))),
      ],
    );
  }
}
