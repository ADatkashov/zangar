import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../realtime/live_reload.dart';
import '../services/services_api.dart';
import '../ui/orders_scope.dart';
import '../ui/price_format.dart';
import '../ui/strings.dart';
import '../ui/team_stats_screen.dart';
import '../ui/v31_company_kit.dart';
import '../ui/v31_work_theme.dart';
import 'app_settings.dart';
import 'app_settings_screen.dart';
import 'company_load_error.dart';
import 'company_profile.dart';
import 'company_screen.dart';
import 'hub_figures.dart';
import 'hub_reviews_row.dart';
import 'workspace_switch_button.dart';

/// V3.1 «Бизнес» (BZ-V3-110): the company, its money at a glance and the way to everything about it.
/// Shows no tokens and no personal data.
///
/// The hub is fed by the partner profile (falling back to the onboarding application);
/// editing goes through `PUT /partner/profile` when the host wires [onEditCompany].
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.settings,
    required this.onSignOut,
    this.companyLoader,
    this.scheduleLoader,
    this.onOpenServices,
    this.onOpenReviews,
    this.onOpenDisputes,
    this.onOpenNotifications,
    this.onOpenPayments,
    this.onOpenMarketing,
    this.onEditCompany,
    this.services,
  });
  final AppSettings settings;
  final VoidCallback onSignOut;

  /// Counts the active services under the row; null shows no count.
  final ServicesApi? services;

  /// Opens services and prices; null hides the row.
  final VoidCallback? onOpenServices;

  /// Opens the customer-reviews screen; null hides the entry row (widget-test hosts without an orders API).
  final VoidCallback? onOpenReviews;

  /// Opens the partner disputes list; null hides the entry row.
  final VoidCallback? onOpenDisputes;

  /// Opens the notifications feed; null hides the bell.
  final VoidCallback? onOpenNotifications;

  /// Opens payments and finance (OWNER/MANAGER); null hides the row.
  final VoidCallback? onOpenPayments;

  /// Opens the company's marketing; null hides the row (the role sees neither figures nor codes).
  final VoidCallback? onOpenMarketing;

  /// Opens the company edit form for the loaded profile; null keeps the honest
  /// "editing unavailable" note (hosts without an onboarding/partner API).
  final Future<bool> Function(CompanyProfile profile)? onEditCompany;

  /// Loads the read-only company profile for a language. Null hides the company rows
  /// (hosts that have no onboarding API, e.g. older widget tests).
  final Future<CompanyProfile> Function(String lang)? companyLoader;

  /// The partner's weekly working schedule for the company screen; null hides the row.
  final Future<List<WorkDay>> Function()? scheduleLoader;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with LiveReload<ProfileScreen> {
  Future<CompanyProfile>? _future;
  String? _futureLang;
  HubFigures _figures = const HubFigures();
  bool _covered = false;
  bool _requested = false;
  int _revision = 0;
  int _reviewsRevision = 0;

  @override
  Set<String> get liveTopics => const {
    RealtimeTopics.application,
    RealtimeTopics.membership,
    RealtimeTopics.availability,
    RealtimeTopics.payment,
    RealtimeTopics.order,
    RealtimeTopics.chat,
  };

  /// The hub is replaced only by a successful answer, without the loading skeleton.
  @override
  Future<void> liveReload() async {
    final figures = _loadFigures();
    final lang = _futureLang;
    if (lang != null && widget.companyLoader != null) {
      final profile = await widget.companyLoader!(lang);
      if (!mounted || lang != _futureLang) return;
      setState(() {
        _future = SynchronousFuture(profile);
      });
    }
    await figures;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The figures are read again when a screen opened from the hub closes.
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (!_requested || (current && _covered)) _loadFigures();
    if (current && _covered) _reviewsRevision++;
    _requested = true;
    _covered = !current;
  }

  Future<void> _loadFigures() async {
    final api = OrdersScope.maybeOf(context);
    if (api == null) return;
    final revision = ++_revision;
    final figures = await HubFigures.load(api, payments: PartnerAccessScope.of(context).canHandlePayments && widget.onOpenPayments != null, now: DateTime.now(), services: widget.services);
    if (mounted && revision == _revision) setState(() => _figures = figures);
  }

  Future<CompanyProfile> _loadFor(String lang) {
    if (_future == null || _futureLang != lang) {
      _futureLang = lang;
      _future = widget.companyLoader!(lang);
    }
    return _future!;
  }

  void _retry() => setState(() {
    _future = null;
    _futureLang = null;
  });

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  void _openCompany() => _push(CompanyScreen(
    loader: widget.companyLoader!,
    scheduleLoader: widget.scheduleLoader,
    onEdit: widget.onEditCompany == null
        ? null
        : (profile) async {
            final changed = await widget.onEditCompany!(profile);
            if (changed && mounted) _retry();
            return changed;
          },
  ));

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: Column(children: [
        _header(context, s),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: RefreshIndicator(
              onRefresh: () async {
                _retry();
                _reviewsRevision++;
                await _loadFigures();
              },
              child: ListView(
                key: const Key('profile'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(v31Gutter, 0, v31Gutter, 24),
                children: [
                  const WorkspaceSegments(padding: EdgeInsets.only(bottom: 16)),
                  if (widget.companyLoader != null) _company(context, s),
                  ..._stats(context, s),
                  ..._rows(context, s),
                  const WorkspaceSwitchButton(),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _header(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(v31Gutter, 12, 8, 12),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(s['hubTitle'], style: ZV31Text.headline.copyWith(color: z.ink)))),
          Semantics(
            // The identifier is a test hook for the DEV capture: a tooltip is not readable there.
            identifier: 'open-app-settings',
            child: IconButton(
              key: const Key('open-app-settings'),
              tooltip: s['settingsTitle'],
              onPressed: () => _push(AppSettingsScreen(settings: widget.settings, onSignOut: widget.onSignOut)),
              icon: Icon(Icons.wb_sunny_outlined, color: z.ink),
            ),
          ),
          if (widget.onOpenNotifications != null)
            ZV31IconButton(
              key: const Key('open-notifications'),
              glyph: ZV31Glyph.bell,
              label: s['notificationsTitle'],
              badge: _figures.unread,
              onPressed: widget.onOpenNotifications,
            ),
        ]),
      ),
    );
  }

  Widget _company(BuildContext context, Strings s) => FutureBuilder<CompanyProfile>(
    future: _loadFor(s.lang),
    builder: (context, snapshot) {
      final profile = snapshot.data;
      if (profile != null) {
        final title = profile.tradeName ?? profile.legalName ?? s['account'];
        final subtitle = [
          ?profile.city,
          if (profile.status == 'ACTIVE') s['hubCompanyChecked'] else if (profile.status.isNotEmpty) profile.status,
        ].join(' · ');
        return ZV31ListRow(
          key: const Key('company-hub'),
          title: title,
          subtitle: subtitle.isEmpty ? null : subtitle,
          leading: V31Avatar(title),
          onTap: _openCompany,
        );
      }
      if (snapshot.hasError) return CompanyLoadError(onRetry: _retry);
      return const ZSkeleton(key: Key('company-loading'), height: 66);
    },
  );

  List<Widget> _stats(BuildContext context, Strings s) {
    final awaiting = _figures.awaiting;
    final received = _figures.received;
    if (awaiting == null || received == null) return const [];
    return [
      const SizedBox(height: 12),
      V31StatPair(
        V31Stat(
          key: const Key('hub-awaiting'),
          label: s['hubAwaiting'],
          value: '$awaiting',
          hint: pluralWord(s, 'hubPayments', awaiting),
          valueColor: awaiting > 0 ? ZV31.of(context).warningFg : null,
          onTap: widget.onOpenPayments,
        ),
        V31Stat(
          key: const Key('hub-received'),
          label: s['hubPaid'],
          value: formatPrice(received),
          hint: s['hubForMonth'].replaceAll('{m}', s['hubMonths'].split(',')[DateTime.now().month - 1]),
          onTap: widget.onOpenPayments,
        ),
      ),
      const SizedBox(height: 4),
    ];
  }

  List<Widget> _rows(BuildContext context, Strings s) {
    final api = OrdersScope.maybeOf(context);
    final open = _figures.openDisputes ?? 0;
    final rows = <Widget>[];
    void add(String key, IconData icon, String title, VoidCallback? onTap, [String? subtitle]) {
      if (onTap == null) return;
      rows.add(ZV31ListRow(key: Key(key), title: title, subtitle: subtitle, leading: V31Tile(icon), onTap: onTap));
    }

    add('open-payments', Icons.account_balance_wallet_outlined, s['payHubTitle'], widget.onOpenPayments);
    add('hub-team-stats', Icons.bar_chart, s['hubTeamAnalytics'], api == null ? null : () => _push(TeamStatsScreen(api: api)));
    final active = _figures.activeServices;
    add('open-services', Icons.build_outlined, s['svcTitle'], widget.onOpenServices,
        active == null ? null : '$active ${pluralWord(s, 'hubActive', active)}');
    final openReviews = widget.onOpenReviews;
    if (openReviews != null) rows.add(HubReviewsRow(key: const Key('hub-reviews'), api: api, revision: _reviewsRevision, onTap: openReviews));
    add('open-disputes', Icons.verified_user_outlined, s['disputesTitle'], widget.onOpenDisputes,
        open > 0 ? '$open ${pluralWord(s, 'hubOpen', open)}' : null);
    add('open-company', Icons.apartment_outlined, s['companyTitle'], widget.companyLoader == null ? null : _openCompany);
    add('open-marketing', Icons.campaign_outlined, s['mktTitle'], widget.onOpenMarketing);
    return [for (final (i, row) in rows.indexed) ...[if (i > 0) const Divider(), row]];
  }
}
