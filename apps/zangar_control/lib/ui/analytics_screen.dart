import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../shell/overview_stats.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'orders_screen.dart' show orderStatusKind, orderStatusLabel;
import 'strings.dart';

/// Analytics section (slots 088-089, honest partial): aggregates computed over the
/// already-loaded newest-first control samples (orders ≤200, payments ≤500).
/// The references' period ranges, previous-period deltas, registered-user counts
/// and export have no backend source and are not faked; the sample limits are
/// stated on screen. Slots 090-096 (clients/business/specialists/services/
/// retention/reports breakdowns) stay blocked in the matrix.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, required this.api, this.catalog, this.partners, this.onGoHome, this.onGoSettings});
  final ControlOrdersApi api;
  final CatalogApi? catalog;
  final PartnersApi? partners;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  List<ControlOrder>? _orders;
  List<ControlPayment> _payments = const [];
  List<ClientRow> _clients = const [];
  List<Partner> _partners = const [];
  List<GlobalSpecialist> _specialists = const [];
  List<CatalogService> _services = const [];
  List<ControlPayout> _payouts = const [];
  int _tab = 0; // 0 overview, 1 clients, 2 business, 3 specialists, 4 services, 5 finance
  Map<String, String> _categoryNames = const {};
  Map<String, String> _cityNames = const {};
  Object? _error;
  bool _loading = true;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load(Strings.of(context).lang);
    }
  }

  Future<void> _load(String lang) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await widget.api.list();
      List<ControlPayment> payments = const [];
      try {
        payments = await widget.api.payments();
      } catch (_) {
        payments = const [];
      }
      var categories = const <String, String>{};
      var cities = const <String, String>{};
      final catalog = widget.catalog;
      if (catalog != null) {
        try {
          final cats = await catalog.categories();
          categories = {for (final c in cats) c.id: c.title(lang)};
          final list = await catalog.cities(lang);
          cities = {for (final c in list) c.slug: c.name};
        } catch (_) {
          categories = const {};
          cities = const {};
        }
      }
      var clients = const <ClientRow>[];
      var partners = const <Partner>[];
      var specialists = const <GlobalSpecialist>[];
      var services = const <CatalogService>[];
      var payouts = const <ControlPayout>[];
      try {
        payouts = await widget.api.payouts();
      } catch (_) {
        payouts = const [];
      }
      final cat = widget.catalog;
      if (cat != null) {
        try {
          clients = await cat.clients();
        } catch (_) {
          clients = const [];
        }
        try {
          services = await cat.services();
        } catch (_) {
          services = const [];
        }
      }
      final pApi = widget.partners;
      if (pApi != null) {
        try {
          partners = await pApi.partners();
        } catch (_) {
          partners = const [];
        }
        try {
          specialists = await pApi.controlSpecialists();
        } catch (_) {
          specialists = const [];
        }
      }
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _payments = payments;
        _categoryNames = categories;
        _cityNames = cities;
        _clients = clients;
        _partners = partners;
        _specialists = specialists;
        _services = services;
        _payouts = payouts;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _orders = null;
          _payments = const [];
          _clients = const [];
          _partners = const [];
          _specialists = const [];
          _services = const [];
          _payouts = const [];
          _categoryNames = const {};
          _cityNames = const {};
        }
        _error = e;
        _loading = false;
      });
    }
  }

  static String _money(int v) {
    final digits = v.abs().toString();
    final buf = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    return '$buf ₸';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final orders = _orders;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['tabAnalytics'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['anaSubtitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(color: z.muted)),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('ana-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : () => _load(s.lang),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _topTab('ana-tab-overview', s['anaTabOverview'], _tab == 0, () => setState(() => _tab = 0)),
                _topTab('ana-tab-clients', s['anaTabClients'], _tab == 1, () => setState(() => _tab = 1)),
                _topTab('ana-tab-business', s['anaTabBusiness'], _tab == 2, () => setState(() => _tab = 2)),
                _topTab('ana-tab-specialists', s['anaTabSpecialists'], _tab == 3, () => setState(() => _tab = 3)),
                _topTab('ana-tab-services', s['anaTabServices'], _tab == 4, () => setState(() => _tab = 4)),
                _topTab('ana-tab-finance', s['anaTabFinance'], _tab == 5, () => setState(() => _tab = 5)),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading && orders == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 96)),
                    ],
                  )
                : (_error != null && orders == null)
                ? _errorBody(s)
                : _tab == 0
                ? _body(s, orders ?? const [])
                : _tabBody(s, orders ?? const []),
          ),
        ],
      ),
    );
  }

  Widget _topTab(String key, String label, bool selected, VoidCallback onTap) {
    final t = Theme.of(context).textTheme;
    const violet = Color(0xFF7939E4);
    return InkWell(
      key: Key(key),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: selected ? violet : Colors.transparent, width: 2)),
        ),
        child: Text(
          label,
          style: t.titleSmall?.copyWith(
            color: selected ? violet : ZangarColors.of(context).muted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  List<MapEntry<String, int>> _top(Map<String, int> m, int n) {
    final entries = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(n).toList();
  }

  Widget _groupCard(Strings s, String key, String title, List<MapEntry<String, int>> rows, String Function(String) label, int total) {
    final t = Theme.of(context).textTheme;
    final maxCount = rows.isEmpty ? 0 : rows.first.value;
    return ZCard(
      key: Key(key),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (rows.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else
            for (final e in rows) _barRow(label(e.key), e.value, maxCount, total),
        ],
      ),
    );
  }

  Widget _tabBody(Strings s, List<ControlOrder> orders) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView(
      key: Key('ana-tab-scroll-$_tab'),
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              switch (_tab) {
                1 => _clientsTab(s),
                2 => _businessTab(s, orders),
                3 => _specialistsTab(s),
                4 => _servicesTab(s),
                _ => _financeTab(s),
              },
              const SizedBox(height: ZSpace.md),
              Text(s['anaNote'], style: t.bodySmall?.copyWith(color: z.muted)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpiRow(List<Widget> kpis) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: kpis)),
    );
  }

  Widget _clientsTab(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final clients = [..._clients]..sort((a, b) => b.orders.compareTo(a.orders));
    final repeat = clients.isEmpty ? 0 : (clients.where((c) => c.orders > 1).length * 100 / clients.length).round();
    final totalOrders = clients.fold<int>(0, (a, c) => a + c.orders);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiRow([
          _kpi('kpi-ana-clients', s['anaClientsCount'], '${clients.length}', Icons.people_outline, const Color(0xFF7939E4)),
          _kpi('kpi-ana-client-orders', s['anaOrders'], '$totalOrders', Icons.receipt_long_outlined, const Color(0xFF7939E4)),
          _kpi('kpi-ana-repeat', s['anaRepeatShare'], '$repeat%', Icons.replay_outlined, const Color(0xFF2FA46E)),
        ]),
        const SizedBox(height: ZSpace.md),
        ZCard(
          key: const Key('ana-top-clients'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['anaTopClients'], style: t.titleMedium),
              const SizedBox(height: ZSpace.md),
              if (clients.isEmpty)
                Text(s['dashNoOrders'], style: t.bodyMedium)
              else
                for (final c in clients.take(10))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.displayName?.trim().isNotEmpty == true ? c.displayName! : s['clientNoName'],
                            style: t.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (c.lastOrderAt != null)
                          Flexible(child: Text(formatWhen(s.lang, c.lastOrderAt!), style: t.bodySmall?.copyWith(color: z.muted), maxLines: 1, overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: ZSpace.sm),
                        Flexible(child: Text('${c.orders}', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.end)),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _businessTab(Strings s, List<ControlOrder> orders) {
    final partners = _partners;
    final now = DateTime.now();
    final withServices = partners.where((p) => p.servicesCount > 0).length;
    final fresh = partners.where((p) => p.createdAt != null && !p.createdAt!.isBefore(now.subtract(const Duration(days: 7)))).length;
    final byCity = <String, int>{};
    for (final p in partners) {
      final slug = (p.city ?? '').isEmpty ? '—' : p.city!;
      byCity[slug] = (byCity[slug] ?? 0) + 1;
    }
    final byPartner = <String, int>{};
    for (final o in orders) {
      byPartner[o.partnerName] = (byPartner[o.partnerName] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiRow([
          _kpi('kpi-ana-companies', s['anaCompanies'], '${partners.length}', Icons.business_outlined, const Color(0xFF7939E4)),
          _kpi('kpi-ana-with-services', s['anaWithServices'], '$withServices', Icons.handyman_outlined, const Color(0xFF2FA46E)),
          _kpi('kpi-ana-new7', s['anaNew7'], '$fresh', Icons.auto_awesome_outlined, const Color(0xFF7939E4)),
        ]),
        const SizedBox(height: ZSpace.md),
        _groupCard(s, 'ana-by-city-partners', s['anaByCityPartners'], _top(byCity, 8), (slug) => _cityNames[slug] ?? slug, partners.length),
        const SizedBox(height: ZSpace.md),
        _groupCard(s, 'ana-top-partners-tab', s['anaTopPartners'], _top(byPartner, 8), (name) => name, orders.length),
      ],
    );
  }

  Widget _specialistsTab(Strings s) {
    final all = _specialists;
    final linked = all.where((g) => g.linked).length;
    final verified = all.where((g) => g.verified).length;
    final byCompany = <String, int>{};
    for (final g in all) {
      byCompany[g.partnerName] = (byCompany[g.partnerName] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiRow([
          _kpi('kpi-ana-spec-total', s['anaSpecTotal'], '${all.length}', Icons.badge_outlined, const Color(0xFF7939E4)),
          _kpi('kpi-ana-spec-linked', s['anaSpecLinked'], '$linked', Icons.link, const Color(0xFF2FA46E)),
          _kpi('kpi-ana-spec-verified', s['anaSpecVerified'], '$verified', Icons.fact_check_outlined, const Color(0xFFF59E0B)),
        ]),
        const SizedBox(height: ZSpace.md),
        _groupCard(s, 'ana-by-company', s['anaByCompany'], _top(byCompany, 8), (name) => name, all.length),
      ],
    );
  }

  Widget _servicesTab(Strings s) {
    final services = _services;
    final active = services.where((c) => c.active).length;
    final featured = services.where((c) => c.featured).length;
    final catIds = services.map((c) => c.categoryId).whereType<String>().toSet();
    final byCategory = <String, int>{};
    final byCity = <String, int>{};
    for (final c in services) {
      if (!c.active) continue;
      final cat = c.categoryId == null ? '—' : (_categoryNames[c.categoryId] ?? c.categoryId!);
      byCategory[cat] = (byCategory[cat] ?? 0) + 1;
      byCity[c.city] = (byCity[c.city] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiRow([
          _kpi('kpi-ana-svc-active', s['anaActiveServices'], '$active', Icons.handyman_outlined, const Color(0xFF7939E4)),
          _kpi('kpi-ana-svc-featured', s['anaFeatured'], '$featured', Icons.star_outline, const Color(0xFFF59E0B)),
          _kpi('kpi-ana-svc-cats', s['anaCategoriesCount'], '${catIds.length}', Icons.category_outlined, const Color(0xFF2FA46E)),
        ]),
        const SizedBox(height: ZSpace.md),
        _groupCard(s, 'ana-svc-by-category', s['anaByCategories'], _top(byCategory, 8), (name) => name, active),
        const SizedBox(height: ZSpace.md),
        _groupCard(s, 'ana-svc-by-city', s['anaByCities'], _top(byCity, 8), (slug) => _cityNames[slug] ?? slug, active),
      ],
    );
  }

  Widget _financeTab(Strings s) {
    final succeeded = [for (final p in _payments) if (p.status == 'succeeded') p];
    final paidOk = succeeded.fold<int>(0, (a, p) => a + p.amountTenge);
    final commission = succeeded.fold<int>(0, (a, p) => a + p.commissionTenge);
    final refunded = _payments.fold<int>(0, (a, p) => a + p.refundedTenge);
    final net = _payouts.fold<int>(0, (a, p) => a + p.netTenge);
    final byStatus = <String, int>{};
    for (final p in _payments) {
      byStatus[p.status] = (byStatus[p.status] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiRow([
          _kpi('kpi-ana-fin-paid', s['anaPaymentsOk'], _money(paidOk), Icons.payments_outlined, const Color(0xFF7939E4)),
          _kpi('kpi-ana-fin-commission', s['anaFinCommission'], _money(commission), Icons.percent_outlined, const Color(0xFF7939E4)),
          _kpi('kpi-ana-fin-refunded', s['anaFinRefunded'], _money(refunded), Icons.money_off_outlined, const Color(0xFFF59E0B)),
          _kpi('kpi-ana-fin-net', s['anaFinPayoutsNet'], _money(net), Icons.account_balance_wallet_outlined, const Color(0xFF2FA46E)),
        ]),
        const SizedBox(height: ZSpace.md),
        _groupCard(s, 'ana-by-pay-status', s['anaByPayStatus'], _top(byStatus, 8), (status) => paymentStatusLabel(s, status), _payments.length),
      ],
    );
  }

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return ZErrorState(
      key: const Key('ana-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: () => _load(s.lang),
    );
  }

  Widget _kpi(String key, String label, String value, IconData icon, Color tint) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 230,
        child: ZCard(
          key: Key(key),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: t.bodySmall?.copyWith(color: z.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text(value, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barRow(String label, int count, int max, int total) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final frac = max <= 0 ? 0.0 : count / max;
    final share = total <= 0 ? 0 : (count * 100 / total).round();
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.xs),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(label, style: t.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            flex: 4,
            child: LayoutBuilder(
              builder: (context, bounds) => Container(
                height: 10,
                decoration: BoxDecoration(
                  color: z.outline.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: bounds.maxWidth * frac.clamp(0.0, 1.0),
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFF7939E4),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          SizedBox(
            width: 92,
            child: Text('$count · $share%', style: t.bodySmall?.copyWith(color: z.muted), textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }

  Widget _body(Strings s, List<ControlOrder> orders) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final now = DateTime.now();
    final days = dailyCounts(orders, 14, now);
    final counts = statusCounts(orders);
    final completed = orders.where((o) => o.status == 'completed').length;
    final doneShare = orders.isEmpty ? 0 : (completed * 100 / orders.length).round();
    final gmv = orders.where((o) => o.status == 'completed').fold<int>(0, (a, o) => a + (o.priceFrom ?? 0));
    final paidOk = _payments.where((p) => p.status == 'succeeded').fold<int>(0, (a, p) => a + p.amountTenge);

    final byCity = <String, int>{};
    final byCategory = <String, int>{};
    final byPartner = <String, int>{};
    for (final o in orders) {
      byCity[o.city ?? '—'] = (byCity[o.city ?? '—'] ?? 0) + 1;
      final cat = o.categoryId == null ? '—' : (_categoryNames[o.categoryId] ?? o.categoryId!);
      byCategory[cat] = (byCategory[cat] ?? 0) + 1;
      byPartner[o.partnerName] = (byPartner[o.partnerName] ?? 0) + 1;
    }
    List<MapEntry<String, int>> top(Map<String, int> m, int n) {
      final entries = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      return entries.take(n).toList();
    }

    Color colorFor(String status) => switch (orderStatusKind(status)) {
          ZStatusKind.pending => z.pending.fg,
          ZStatusKind.confirmed => const Color(0xFF7939E4),
          ZStatusKind.success => const Color(0xFF2FA46E),
          ZStatusKind.declined => const Color(0xFF9AA1AD),
          ZStatusKind.danger => z.danger,
          ZStatusKind.neutral => z.muted,
        };

    final anchor = orders.isEmpty
        ? now
        : orders.map((o) => DateTime(o.createdAt.year, o.createdAt.month, o.createdAt.day)).reduce((a, b) => a.isAfter(b) ? a : b);
    String fmtDay(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

    final dynamics = ZCard(
      key: const Key('ana-dynamics'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['anaDynamics'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (orders.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else ...[
            SizedBox(
              height: 140,
              child: CustomPaint(painter: _AreaPainter(days), size: Size.infinite),
            ),
            const SizedBox(height: ZSpace.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Text(fmtDay(anchor.subtract(const Duration(days: 13))), style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Flexible(child: Text(fmtDay(anchor), style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end)),
              ],
            ),
          ],
        ],
      ),
    );

    final byStatus = ZCard(
      key: const Key('ana-by-status'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['anaByStatus'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (counts.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 132,
                  height: 132,
                  child: CustomPaint(
                    painter: _DonutPainter([
                      for (final e in counts.entries) (colorFor(e.key), e.value),
                    ]),
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final e in counts.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(color: colorFor(e.key), shape: BoxShape.circle),
                              ),
                              const SizedBox(width: ZSpace.xs),
                              Expanded(flex: 3, child: Text(orderStatusLabel(s, e.key), style: t.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                              Flexible(
                                flex: 2,
                                child: Text(
                                  '${e.value} · ${orders.isEmpty ? 0 : (e.value * 100 / orders.length).round()}%',
                                  style: t.bodySmall?.copyWith(color: z.muted),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );

    Widget barsCard(String key, String titleKey, List<MapEntry<String, int>> rows, String Function(String) label) {
      final maxCount = rows.isEmpty ? 0 : rows.first.value;
      return ZCard(
        key: Key(key),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s[titleKey], style: t.titleMedium),
            const SizedBox(height: ZSpace.md),
            if (rows.isEmpty)
              Text(s['dashNoOrders'], style: t.bodyMedium)
            else
              for (final e in rows) _barRow(label(e.key), e.value, maxCount, orders.length),
          ],
        ),
      );
    }

    final byCities = barsCard('ana-by-cities', 'anaByCities', top(byCity, 8), (slug) => _cityNames[slug] ?? slug);
    final byCategories = barsCard('ana-by-categories', 'anaByCategories', top(byCategory, 8), (name) => name);
    final topPartners = barsCard('ana-top-partners', 'anaTopPartners', top(byPartner, 8), (name) => name);

    return ListView(
      key: const Key('ana-scroll'),
      padding: EdgeInsets.zero,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: IntrinsicHeight(
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _kpi('kpi-ana-orders', s['anaOrders'], '${orders.length}', Icons.receipt_long_outlined, const Color(0xFF7939E4)),
              _kpi('kpi-ana-done', s['anaDoneShare'], '$doneShare%', Icons.check_circle_outline, const Color(0xFF2FA46E)),
              _kpi('kpi-ana-gmv', s['anaGmv'], _money(gmv), Icons.payments_outlined, const Color(0xFF7939E4)),
              _kpi('kpi-ana-paid', s['anaPaymentsOk'], _money(paidOk), Icons.account_balance_wallet_outlined, const Color(0xFF2FA46E)),
            ],
          ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              dynamics,
              const SizedBox(height: ZSpace.md),
              LayoutBuilder(
                builder: (context, bounds) {
                  if (bounds.maxWidth >= 900) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: byStatus),
                        const SizedBox(width: ZSpace.md),
                        Expanded(child: byCities),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      byStatus,
                      const SizedBox(height: ZSpace.md),
                      byCities,
                    ],
                  );
                },
              ),
              const SizedBox(height: ZSpace.md),
              byCategories,
              const SizedBox(height: ZSpace.md),
              topPartners,
              const SizedBox(height: ZSpace.md),
              Text(s['anaNote'], key: const Key('ana-note'), style: t.bodySmall?.copyWith(color: z.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _AreaPainter extends CustomPainter {
  _AreaPainter(this.values);
  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    final maxV = math.max(1, values.reduce(math.max));
    final stepX = values.length == 1 ? size.width : size.width / (values.length - 1);
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(i * stepX, size.height - (values[i] / maxV) * (size.height - 8) - 4),
    ];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    const violet = Color(0xFF7939E4);
    canvas.drawPath(fill, Paint()..color = violet.withValues(alpha: 0.18));
    canvas.drawPath(
      line,
      Paint()
        ..color = violet
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_AreaPainter old) => old.values != values;
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments);
  final List<(Color, int)> segments;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<int>(0, (a, e) => a + e.$2);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    var start = -math.pi / 2;
    for (final (color, value) in segments) {
      final sweep = (value / total) * 2 * math.pi;
      canvas.drawArc(
        rect.deflate(14),
        start,
        sweep,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 20,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.segments != segments;
}
