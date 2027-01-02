import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../partners/partners_api.dart';
import '../partners/performance.dart';
import 'company_add_specialist.dart';
import 'company_card_phone.dart';
import 'company_member_audit.dart';
import 'company_parts.dart';
import 'localization/people_loc.dart';
import 'paged_view.dart';
import 'people_v31.dart';
import 'specialist_open.dart';
import 'strings.dart';
import '../realtime/live.dart';

/// Where the operator wants to go from the company card.
enum CompanyAction { accrual, orders, rating }

/// Company card (018; ref 039 header and team list): a full page with Back, popping with the chosen [CompanyAction].
/// Company ID, employee phones and dates are not in the Control contract, so they are not shown. Role and invitation
/// history comes from the membership audit and needs AUDIT_READ.
class CompanyCardScreen extends StatefulWidget {
  const CompanyCardScreen({super.key, required this.partner, required this.partners, required this.actions});
  final Partner partner;
  final PartnersApi partners;

  /// Destinations the current backends can actually serve.
  final Set<CompanyAction> actions;

  @override
  State<CompanyCardScreen> createState() => _CompanyCardScreenState();
}

class _CompanyCardScreenState extends State<CompanyCardScreen> {
  late Future<List<Specialist>> _team = widget.partners.specialists(widget.partner.id);

  late Future<PerformanceReport>? _metrics = _fetchMetrics();

  Future<PerformanceReport>? _fetchMetrics() => switch (widget.partners) {
    final PerformanceApi api => api.performance(id: widget.partner.id, specialist: false),
    _ => null,
  };

  Future<void> _refreshLive() => silently(() => widget.partners.specialists(widget.partner.id), (team) {
    if (mounted) setState(() { _team = SynchronousFuture(team); });
  });

  Future<void> _add() async {
    if (!await addSpecialist(context, widget.partners, widget.partner.id) || !mounted) return;
    setState(() {
      _team = widget.partners.specialists(widget.partner.id);
    });
  }

  void _reload() => setState(() {
    _team = widget.partners.specialists(widget.partner.id);
    _metrics = _fetchMetrics();
  });

  /// The team row knows a name and an id; the profile needs the specialist's record.
  Future<void> _openMember(Specialist member) async {
    final strings = Strings.of(context);
    GlobalSpecialist? person;
    try {
      person = (await widget.partners.controlSpecialists()).where((g) => g.id == member.id).firstOrNull;
    } on Object {
      person = null;
    }
    if (!mounted) return;
    if (person == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings['dirFailed'])));
      return;
    }
    await openSpecialistProfile(context, widget.partners, null, person);
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.business,
    onRefresh: _refreshLive,
    child: PeopleTheme(builder: _screen),
  );

  Widget _screen(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 700;
    final side = compact ? 16.0 : 24.0;
    if (MediaQuery.sizeOf(context).width < 600) {
      return Scaffold(
        appBar: AppBar(centerTitle: true, title: Text(widget.partner.name)),
        body: CompanyCardPhone(
          partner: widget.partner,
          team: _team,
          metrics: _metrics,
          onOpen: _openMember,
          onAdd: AccessScope.can(context, Perm.partnersManage) ? _add : null,
          onRetry: _reload,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(),
      body: LayoutBuilder(
        builder: (context, bounds) {
          final wide = bounds.maxWidth >= 860 && MediaQuery.textScalerOf(context).scale(16) <= 20;
          return ListView(
            key: const Key('company-card'),
            padding: EdgeInsets.fromLTRB(side, 0, side, 24),
            children: [
              _header(context),
              const SizedBox(height: 16),
              if (_metrics != null) ...[_metricsRow(context), const SizedBox(height: 16)],
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 360, child: _about(context)),
                    const SizedBox(width: 16),
                    Expanded(child: _charts(context)),
                  ],
                )
              else ...[
                _about(context),
                const SizedBox(height: 16),
                _charts(context),
              ],
              if (widget.partners case final MemberAuditApi audit when AccessScope.can(context, Perm.auditRead)) ...[
                const SizedBox(height: 16),
                CompanyMemberAudit(api: audit, partnerId: widget.partner.id),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final p = widget.partner;
    final trade = p.tradeName?.trim() ?? '';
    final active = p.servicesCount > 0;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.name, style: ZV31Text.title.copyWith(color: z.ink)),
            if (trade.isNotEmpty && trade != p.name) Text(trade, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PTag(tone: active ? PTone.success : PTone.neutral, label: active ? s['bizStActive'] : s['bizStEmpty']),
            if (AccessScope.can(context, Perm.partnersManage))
              OutlinedButton.icon(
                key: const Key('company-add-specialist'),
                style: outlineButton(context),
                onPressed: _add,
                icon: const Icon(Icons.add, size: 20),
                label: Text(PeopleStrings.of(context)['addSpecialist']),
              ),
          ],
        ),
      ],
    );
  }

  Widget _metricsRow(BuildContext context) {
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    return FutureBuilder<PerformanceReport>(
      future: _metrics,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 96);
        final r = snapshot.data;
        if (r == null) {
          return LoadFailure(
            error: snapshot.error ?? p['metricsFailed'],
            onRetry: () => setState(() {
              _metrics = _fetchMetrics();
            }),
          );
        }
        return PKpiRow(
          tiles: [
            PKpi(label: p['orders30'], value: '${r.orders30}'),
            PKpi(label: p['completed30'], value: '${r.completed30}'),
            PKpi(label: p['doneShare'], value: completionShare(r)),
            PKpi(
              label: p['rating'],
              value: r.rating == null ? '—' : ratingText(s.lang, r.rating!),
              hint: p['ratingHint'],
            ),
          ],
        );
      },
    );
  }

  Widget _about(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final p = widget.partner;
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['bizFacts'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          const SizedBox(height: 4),
          PLine(s['bizThCity'], p.city ?? '—'),
          if ((p.phone ?? '').isNotEmpty) PLine(s['bizPhone'], p.phone!),
          PLine(s['bizThServices'], '${p.servicesCount}'),
          PLine(s['bizThOrders'], '${p.ordersCount}'),
          PLine(s['bizThSpecialists'], '${p.specialistsCount}'),
          if (p.createdAt != null) PLine(s['bizThCreated'], shortDate(s.lang, p.createdAt)),
          const SizedBox(height: 12),
          Text(s['bizThSpecialists'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          FutureBuilder<List<Specialist>>(
            future: _team,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 72);
              if (snapshot.hasError) {
                return ZErrorState(
                  title: s['dirFailed'],
                  message: s['dirFailed'],
                  retryLabel: s['retry'],
                  onRetry: () => setState(() {
                    _team = widget.partners.specialists(p.id);
                  }),
                );
              }
              final team = snapshot.data ?? const <Specialist>[];
              return team.isEmpty ? Text(s['specialistNoTeam'], style: muted) : CompanyTeam(team: team);
            },
          ),
          for (final (action, key, icon, label) in [
            (CompanyAction.accrual, 'biz-accrual', Icons.payments_outlined, s['finPayoutDetails']),
            (CompanyAction.orders, 'biz-orders', Icons.history, s['spOrdersHistory']),
            (CompanyAction.rating, 'biz-performance', Icons.star_outline, s['perfTitle']),
          ])
            if (widget.actions.contains(action))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(
                  key: Key(key),
                  style: outlineButton(context),
                  onPressed: () => Navigator.of(context).pop(action),
                  icon: Icon(icon),
                  label: Text(label),
                ),
              ),
        ],
      ),
    );
  }

  Widget _starLine(BuildContext context, int star, int count) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(Icons.star, size: 16, color: z.inkMuted, semanticLabel: '★'),
            const SizedBox(width: 4),
            Expanded(child: Text('$star', style: ZV31Text.body.copyWith(color: z.inkMuted))),
            Text('$count', style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          ],
        ),
      ),
    );
  }

  Widget _charts(BuildContext context) {
    final metrics = _metrics;
    if (metrics == null) return Text(PeopleStrings.of(context)['noMetrics']);
    return FutureBuilder<PerformanceReport>(
      future: metrics,
      builder: (context, snapshot) {
        final r = snapshot.data;
        // Loading and failure are reported by the metrics row above.
        if (r == null) return const SizedBox.shrink();
        final z = ZV31.of(context);
        final p = PeopleStrings.of(context);
        final title = ZV31Text.subtitle.copyWith(color: z.ink);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(p['byMonth'], style: title),
                  const SizedBox(height: 16),
                  MonthBars(months: r.months),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(p['distribution'], style: title),
                  const SizedBox(height: 4),
                  for (var star = 5; star >= 1; star--) _starLine(context, star, r.stars[star - 1]),
                  const SizedBox(height: 8),
                  Text(
                    '${p['praise']}: ${p['punctual']} ${r.punctual} · ${p['quality']} ${r.quality} · ${p['tidy']} ${r.tidy}',
                    style: ZV31Text.caption.copyWith(color: z.inkMuted),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
