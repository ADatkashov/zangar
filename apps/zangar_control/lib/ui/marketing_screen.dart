import 'form_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../marketing/banners_api.dart';
import 'marketing/banner_form.dart';
import '../marketing/marketing_center_api.dart';
import '../marketing/ops/marketing_ops.dart';
import 'marketing/ops/emergency_stop_bar.dart';
import 'marketing/ops/ops_tabs.dart';
import '../marketing/promo_edit_api.dart';
import '../admin/access.dart' show Perm;
import '../admin/access_scope.dart';
import 'marketing/promo_card_screen.dart';
import 'marketing/promo_form.dart';
import 'marketing/promos_view.dart';
import 'localization/loc.dart';
import 'marketing/marketing_dashboard_view.dart';
import 'marketing/marketing_lists.dart';
import 'wired/derive.dart';
import '../disputes/models.dart' show ControlApiException;
import 'access_denied_screen.dart';
import 'section_layout.dart';
import 'dispute_v31.dart' show v31Scope;
import 'v31_tabs.dart';
import 'marketing/marketing_tabs.dart';
import '../shell/phone_sub_page.dart';
import 'strings.dart';
import 'control_palette.dart';

/// Marketing section (slots 083-084): Home banner management on the control
/// banner CRUD — trilingual texts, typed action, city targeting, ordering and
/// visibility. The banner image keeps the existing two-step upload endpoints;
/// attaching an image is a separate step after saving (noted on screen).
/// Campaigns (082), promo codes (085-086) and mailings (087) have no domain
/// entities in the MVP contract and stay blocked in the matrix.
class MarketingScreen extends StatefulWidget {
  const MarketingScreen({super.key, required this.api, this.center, this.promoEdit, this.onGoHome, this.onGoSettings, this.bannersOnly = false});
  final BannersApi api;

  /// Banner manager without the marketing center tabs and page title, for embedding in another section.
  final bool bannersOnly;

  /// Dashboard, promo codes, campaigns and mailings (slots 081/082/085/087). Derived from the HTTP banners client when
  /// not injected; without it the screen is the banner manager only.
  final MarketingCenterApi? center;

  /// Promo card, create, edit and (de)activation (slots 085/086). Derived from [center] when not injected.
  final PromoEditApi? promoEdit;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<MarketingScreen> createState() => _MarketingScreenState();
}

class _MarketingScreenState extends State<MarketingScreen> {
  List<ControlBanner>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  final _search = TextEditingController();
  late final MarketingCenterApi? _center = widget.bannersOnly ? null : widget.center ?? deriveMarketingCenter(widget.api);
  late int _tab = _center == null ? 1 : 0; // 0 dashboard, 1 banners, 2 promos, 3 campaigns, 4 mailings
  late final PromoEditApi? _promoEdit = widget.promoEdit ?? (_center == null ? null : derivePromoEdit(_center));
  int _promoRevision = 0;
  int _campaignRevision = 0;
  int _viewRevision = 0;
  late final MarketingOps? _ops = MarketingOps.of(_center);
  int _opsRevision = 0;
  bool get _bannersTab => _center == null || _tab == 1;

  Future<void> _openPromo(String? id) async {
    final api = _promoEdit!;
    if (id == null) {
      await pushFormPage(context, PromoForm(api: api), phoneTitle: Loc.of(context)['prCreate']);
    } else {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => PromoCardScreen(api: api, id: id)));
    }
    if (mounted) setState(() => _promoRevision++);
  }

  Future<void> _openCampaign(MktCampaignRow? row) async {
    await openCampaign(context, _ops!, row);
    if (mounted) setState(() => _campaignRevision++);
  }

  Widget _tabs(bool subPage) => MarketingTabs(
    tabs: {
      ...const ['mcTabDashboard', 'mcTabBanners', 'mcTabPromos', 'mcTabCampaigns', 'mcTabMailings'].asMap(),
      ...opsTabsFor(context, _ops),
    }..removeWhere((i, _) => i == 1 && _bannersElsewhere),
    selected: _tab,
    onSelected: (i) => setState(() => _tab = i),
    subPage: subPage,
  );

  /// V3.1 draws no banners chip here: banners are a tab of the Home screen section (127:246882). Only an operator who
  /// cannot open that section (no order reading: marketing_admin, marketing_manager) still finds them here.
  bool get _bannersElsewhere => AccessScope.can(context, Perm.ordersRead);

  void _toOverview() => setState(() => _tab = 0);

  /// Whether the open part is a page of its own on the phone shell; tells the shell which bar to draw.
  bool _reportSubPage(BuildContext context) {
    final slot = PhoneSubPageSlot.maybeOf(context);
    final sub = slot != null && _center != null && (_tab == 2 || _tab == 3) && MediaQuery.sizeOf(context).width < v31PhoneWidth;
    PhoneSubPageSlot.report(context, slot, sub ? (title: Loc.of(context)[_tab == 2 ? 'mcTabPromos' : 'mcTabCampaigns'], onBack: _toOverview) : null);
    return sub;
  }

  /// Parts drawn to their V3.1 frames: no title line, the actions stand in the view's own top row.
  bool get _ported => _center != null && (_tab == 0 || _tab == 2 || _tab == 3);

  /// A tab whose permission was withdrawn while open falls back to the dashboard.
  Widget _centerBody() => _tab >= firstOpsTab && opsTabsFor(context, _ops).containsKey(_tab)
      ? KeyedSubtree(key: ValueKey('ops-$_tab-$_opsRevision'), child: opsTabBody(_ops!, _tab))
      : switch (_tab >= firstOpsTab ? 0 : _tab) {
          0 => v31Scope((_) => MarketingDashboardView(
            key: const Key('mkt-dashboard'),
            revision: _viewRevision,
            api: _center!,
            actions: _actions(Strings.of(context)),
          )),
          2 => v31Scope((_) => MarketingPromosView(
            key: const Key('mkt-promos'),
            api: _center!,
            onCreate: _promoEdit != null && _canWrite ? () => _openPromo(null) : null,
            onOpen: _promoEdit == null ? null : _openPromo,
            revision: _promoRevision + _viewRevision,
            actions: _actions(Strings.of(context)),
          )),
          3 => v31Scope((_) => MarketingCampaignsView(
            key: const Key('mkt-campaigns'),
            api: _center!,
            revision: _campaignRevision + _viewRevision,
            onCreate: _ops != null && _canWrite ? () => _openCampaign(null) : null,
            actions: _actions(Strings.of(context)),
            onOpen: _ops != null && AccessScope.can(context, Perm.marketingRead)
                ? _openCampaign
                : null,
          )),
          _ => v31Scope((_) => MarketingMailingsView(
            key: const Key('mkt-mailings'),
            api: _center!,
          )),
        };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.banners();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _items = null;
        }
        _error = e;
        _loading = false;
      });
    }
  }

  String _actionLabel(Strings s, String type) => switch (type) {
        'category' => s['mktActionCategory'],
        'service' => s['mktActionService'],
        _ => s['mktActionCatalog'],
      };

  Future<void> _edit(ControlBanner? b) async {
    final saved = await pushFormPage(context, BannerForm(api: widget.api, banner: b, options: _ops?.options));
    if (saved == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final subPage = _reportSubPage(context);
    final all = _items;
    final q = _query.trim().toLowerCase();
    final visible = [
      for (final b in all ?? const <ControlBanner>[])

        if (q.isEmpty || '${b.titleRu} ${b.titleKk} ${b.titleEn} ${b.subtitleRu}'.toLowerCase().contains(q)) b,
    ];
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_center != null) _tabs(subPage),
          if (!_ported) _header(s, actions: _actions(s)),
          if (_ops != null && AccessScope.can(context, Perm.marketingRead))
            Padding(
              padding: EdgeInsets.symmetric(horizontal: _ported && MediaQuery.sizeOf(context).width >= v31PhoneWidth ? 8 : 0),
              child: EmergencyStopBar(
                key: ValueKey('stop-$_opsRevision-$_tab'),
                api: _ops.budget,
                // The frames draw the switch on the budget tab only; elsewhere the bar shows while the stop is on.
                onlyWhenEngaged: _tab != firstOpsTab,
                offNote: _tab == 0 && MediaQuery.sizeOf(context).width < v31PhoneWidth
                    ? '${Loc.of(context)['mcPeriod30']} · ${Loc.of(context)['mcStopOff']}'
                    : null,
                onChanged: () => setState(() => _opsRevision++),
              ),
            ),
          Expanded(
            child: !_bannersTab
                ? _centerBody()
                : _loading && all == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 72)),
                    ],
                  )
                : (_error != null && all == null)
                ? _errorBody(s)
                : _listBody(s, all ?? const [], visible),
          ),
        ],
      ),
    );
  }

  bool get _canWrite => AccessScope.can(context, Perm.marketingWrite);

  /// Refresh and the create button of the open part.
  List<Widget> _actions(Strings s) {
    final canWrite = _canWrite;
    return [
      // The overview (127:249481) and campaigns (127:249545) frames draw no refresh button.
      if (!widget.bannersOnly && _tab != 0 && _tab != 3)
        IconButton(
          key: const Key('mkt-refresh'),
          tooltip: s['refresh'],
          onPressed: _tab >= firstOpsTab
              ? () => setState(() => _opsRevision++)
              : _tab != 1 && _center != null
              ? () => setState(() => _viewRevision++)
              : (_loading ? null : _load),
          icon: const Icon(Icons.refresh),
        ),
      const SizedBox(width: ZSpace.xs),
      if (_tab == 2 && _promoEdit != null && canWrite)
        _create('mkt-create-promo', Loc.of(context)['mcCreatePromo'], () => _openPromo(null))
      else if (_tab == 3 && _ops != null && canWrite)
        _create('mkt-create-campaign', Loc.of(context)['mk.camp.create'], () => _openCampaign(null))
      else if (_bannersTab && canWrite)
        _create('mkt-create', s['mktCreate'], () => _edit(null)),
    ];
  }

  Widget _create(String key, String label, VoidCallback onPressed) =>
      MediaQuery.sizeOf(context).width < v31PhoneWidth
      ? IconButton.filled(key: Key(key), tooltip: label, onPressed: onPressed, icon: const Icon(Icons.add))
      : IntrinsicWidth(
          child: FilledButton.icon(key: Key(key), onPressed: onPressed, icon: const Icon(Icons.add), label: Text(label)),
        );

  Widget _header(Strings s, {required List<Widget> actions}) => widget.bannersOnly
      ? Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
        )
      : SectionHeader(
          title: s['tabMarketing'],
          subtitle: _bannersTab ? s['mktSubtitle'] : Loc.of(context)['mcSub.$_tab'],
          actions: actions,
        );

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return ZErrorState(
      key: const Key('mkt-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: _load,
    );
  }

  Widget _listBody(Strings s, List<ControlBanner> all, List<ControlBanner> visible) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('mkt-scroll'),
        padding: EdgeInsets.zero,
        children: [
          KpiStrip(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            children: [
              zKpiTile(context, 'kpi-mkt-total', s['mktTotal'], '${all.length}', Icons.campaign_outlined, controlViolet),
              zKpiTile(context, 'kpi-mkt-active', s['mktActiveKpi'], '${all.where((b) => b.active).length}', Icons.play_circle_outline, controlGreen),
              zKpiTile(context, 'kpi-mkt-image', s['mktWithImage'], '${all.where((b) => b.hasImage).length}', Icons.image_outlined, controlAmber),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
            child: TextField(
              key: const Key('mkt-search'),
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(hintText: s['mktSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
            ),
          ),
          if (visible.isEmpty)
            SizedBox(
              height: 320,
              child: ZEmptyState(key: const Key('mkt-empty'), title: s['mktEmpty']),
            )
          else
            LayoutBuilder(
              builder: (context, bounds) {
                final wide = bounds.maxWidth >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;
                return wide ? _table(s, visible) : _cards(s, visible);
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
            child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('mkt-shown'), style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget _cards(Strings s, List<ControlBanner> items) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('mkt-list'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final b = items[i];
        return ZCard(
          key: Key('banner-${b.id}'),
          onTap: AccessScope.can(context, Perm.marketingWrite) ? () => _edit(b) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: controlViolet.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(b.hasImage ? Icons.image_outlined : Icons.campaign_outlined, size: 21, color: controlViolet),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.title(s.lang), style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(
                          [
                            _actionLabel(s, b.actionType),
                            b.cities.isEmpty ? s['mktAllCities'] : b.cities,
                          ].join(' · '),
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Align(
                alignment: Alignment.centerRight,
                child: ZStatusBadge(
                  kind: b.active ? ZStatusKind.success : ZStatusKind.neutral,
                  label: b.active ? s['mktActiveSt'] : s['mktInactiveSt'],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(Strings s, List<ControlBanner> items) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
          flex: flex,
          child: Text(text, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted, fontWeight: FontWeight.w600)),
        );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
          flex: flex,
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight)),
        );
    return ListView(
      key: const Key('mkt-table'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              head(s['mktThBanner'], 34),
              head(s['mktThAction'], 14),
              head(s['mktThCities'], 18),
              head(s['mktThOrder'], 10),
              head(s['catThStatus'], 16),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final b in items)
          InkWell(
            key: Key('banner-${b.id}'),
            onTap: AccessScope.can(context, Perm.marketingWrite) ? () => _edit(b) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 34,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.title(s.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
                        if (b.subtitle(s.lang).isNotEmpty || b.hasImage)
                          Text(
                            [if (b.subtitle(s.lang).isNotEmpty) b.subtitle(s.lang), if (b.hasImage) s['mktHasImage']].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                          ),
                      ],
                    ),
                  ),
                  cell(_actionLabel(s, b.actionType), 14),
                  cell(b.cities.isEmpty ? s['mktAllCities'] : b.cities, 18),
                  cell('${b.sortOrder}', 10),
                  Expanded(
                    flex: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: b.active ? ZStatusKind.success : ZStatusKind.neutral,
                        label: b.active ? s['mktActiveSt'] : s['mktInactiveSt'],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }
}

extension ControlBannerTexts on ControlBanner {
  String subtitle(String lang) => switch (lang) {
        'kk' => subtitleKk,
        'en' => subtitleEn,
        _ => subtitleRu,
      };
}
