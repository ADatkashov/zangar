import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../localization/loc.dart';
import 'marketing_format.dart';
import 'marketing_paged_list.dart';

ZStatusKind _kind(String status) => switch (status.toLowerCase()) {
  'active' => ZStatusKind.success,
  'scheduled' => ZStatusKind.confirmed,
  'paused' || 'draft' => ZStatusKind.pending,
  'failed' || 'cancelled' => ZStatusKind.danger,
  _ => ZStatusKind.neutral,
};

Widget _card(BuildContext context, String key, String title, String? subtitle, String status, String statusLabel, List<String> lines) {
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  return ZCard(
    key: Key(key),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text(title, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: ZSpace.xs),
          Flexible(child: ZStatusBadge(kind: _kind(status), label: statusLabel)),
        ]),
        if (subtitle != null) Text(subtitle, style: t.bodySmall?.copyWith(color: z.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 4),
        for (final line in lines) Text(line, style: t.bodySmall),
      ],
    ),
  );
}


/// Compact KPI wrap used above the campaign and mailing lists.
class KpiStripOf extends StatelessWidget {
  const KpiStripOf({super.key, required this.items});
  final List<(String, String, String)> items; // key, label, value

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
      for (final (k, label, value) in items)
        ZCard(key: Key(k), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: t.bodySmall),
          Text(value, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ])),
    ]);
  }
}

/// Promo codes (slot 085): code, kind, value, limits, period, status. The server stores no promo name and the Control
/// contract has no create/edit, so neither is shown.
class MarketingPromosView extends StatelessWidget {
  const MarketingPromosView({super.key, required this.api});
  final MarketingCenterApi api;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return MarketingPagedList<MktPromoRow>(
      keyPrefix: 'mp',
      statusPrefix: 'mcSt',
      note: l['mcPromoNoName'],
      fetch: (status, q, offset, limit) async => (page: await api.promos(status: status, q: q, offset: offset, limit: limit), summary: null),
      rowBuilder: (context, r) {
        final value = r.kind == 'percent' ? '${r.value}%' : tenge(r.value);
        return _card(context, 'mp-row-${r.id}', r.code, '${codeLabel(l, 'mcPromoKind', r.kind)} · $value', r.status, codeLabel(l, 'mcSt', r.status), [
          '${l['mcPromoUsed']}: ${r.used}${r.totalLimit == null ? '' : ' / ${r.totalLimit}'} · ${r.perUserLimit} ${l['mcPromoPerUser']}',
          '${shortDate(r.startsAt)} – ${shortDate(r.endsAt)}',
          if (r.minOrderTenge > 0) '${l['mcPromoMinOrder']}: ${tenge(r.minOrderTenge)}',
          if (r.budgetTenge != null) '${l['mcPromoBudget']}: ${tenge(r.budgetTenge!)} · ${l['mcPromoSpent']}: ${tenge(r.spentTenge)}',
        ]);
      },
    );
  }
}

/// Campaigns (slot 082) from `/campaigns/page`: budget, spend, views and orders as the server counts them.
class MarketingCampaignsView extends StatelessWidget {
  const MarketingCampaignsView({super.key, required this.api});
  final MarketingCenterApi api;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return MarketingPagedList<MktCampaignRow>(
      keyPrefix: 'mk',
      statusPrefix: 'mcSt',
      note: l['mcCampNote'],
      fetch: (status, q, offset, limit) async {
        final r = await api.campaigns(status: status, q: q, offset: offset, limit: limit);
        return (
          page: r.page,
          summary: KpiStripOf(items: [
            ('mk-kpi-total', l['mcShown'], '${r.page.total}'),
            ('mk-kpi-budget', l['mcCampBudget'], tenge(r.budgetTotalTenge)),
            ('mk-kpi-spent', l['mcCampSpent'], tenge(r.spentTenge)),
          ]),
        );
      },
      rowBuilder: (context, r) => _card(context, 'mk-row-${r.id}', r.name, '${codeLabel(l, 'mcCh', r.channel)} · ${r.objective}', r.status, codeLabel(l, 'mcSt', r.status), [
        if (r.startsAt != null) '${shortDate(r.startsAt!)}${r.endsAt == null ? '' : ' – ${shortDate(r.endsAt!)}'}',
        '${l['mcCampBudget']}: ${tenge(r.budgetTotalTenge)} · ${l['mcCampSpent']}: ${tenge(r.spentTenge)}',
        '${l['mcCampViews']}: ${spaced(r.views)} · ${l['mcCampOrders']}: ${spaced(r.orders)}',
        '${l['mcCampApproval']}: ${r.approvalStatus}',
      ]),
    );
  }
}

/// Mailings (slot 087). Only push has delivery metrics; email/SMS rows say so instead of showing zeros. The chips filter by
/// channel (the server counts mailings per channel).
class MarketingMailingsView extends StatelessWidget {
  const MarketingMailingsView({super.key, required this.api});
  final MarketingCenterApi api;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return MarketingPagedList<MktMailingRow>(
      keyPrefix: 'mm',
      statusPrefix: 'mcCh',
      note: l['mcMailNote'],
      fetch: (channel, q, offset, limit) async {
        final r = await api.mailings(channel: channel, q: q, offset: offset, limit: limit);
        return (
          page: r.page,
          summary: KpiStripOf(items: [
            ('mm-kpi-sent', l['mcMailSent'], spaced(r.sent)),
            ('mm-kpi-failed', l['mcMailFailed'], spaced(r.failed)),
            ('mm-kpi-opened', l['mcMailOpened'], spaced(r.opened)),
            ('mm-kpi-rate', l['mcMailOpenRate'], r.openRateBps == null ? '—' : bps(r.openRateBps!)),
          ]),
        );
      },
      rowBuilder: (context, r) => _card(context, 'mm-row-${r.id}', r.name, '${codeLabel(l, 'mcCh', r.channel)}${r.audience == null ? '' : ' · ${l['mcAudience']}: ${r.audience}'}', r.status, codeLabel(l, 'mcSt', r.status), [
        if (r.startsAt != null) '${l['mcPlanned']}: ${dateTime(r.startsAt!)}',
        if (r.deliverable)
          '${l['mcMailSent']}: ${r.sent} · ${l['mcMailFailed']}: ${r.failed} · ${l['mcMailNoDevice']}: ${r.noDevice} · ${l['mcMailOpened']}: ${r.opened}'
        else
          '${l['mcNoMetrics']}: ${l['mcMailNotDeliverable']}',
      ]),
    );
  }
}
