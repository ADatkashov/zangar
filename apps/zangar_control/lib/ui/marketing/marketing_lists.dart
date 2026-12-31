import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../../marketing/ops/budget_api.dart' show paidChannels;
import '../localization/loc.dart';
import 'marketing_format.dart';
import 'marketing_paged_list.dart';

ZStatusKind marketingStatusKind(String status) => switch (status.toLowerCase()) {
  'active' => ZStatusKind.success,
  'scheduled' => ZStatusKind.confirmed,
  'paused' || 'draft' => ZStatusKind.pending,
  'failed' || 'cancelled' => ZStatusKind.danger,
  _ => ZStatusKind.neutral,
};

Widget marketingRowCard(BuildContext context, String key, String title, String? subtitle, String status, String statusLabel, List<String> lines, {VoidCallback? onTap}) {
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  return ZCard(
    key: Key(key),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text(title, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: ZSpace.xs),
          Flexible(child: ZStatusBadge(kind: marketingStatusKind(status), label: statusLabel)),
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

/// Campaigns (slot 082) from `/campaigns/page`: budget, spend, views and orders as the server counts them.
class MarketingCampaignsView extends StatelessWidget {
  const MarketingCampaignsView({
    super.key,
    required this.api,
    this.onOpen,
    this.revision = 0,
  });
  final MarketingCenterApi api;

  /// Opens one campaign (state, approval, spend gate); null leaves the list read only.
  final ValueChanged<MktCampaignRow>? onOpen;

  /// Changes when a campaign was created or changed, to read the list again.
  final int revision;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return MarketingPagedList<MktCampaignRow>(
      keyPrefix: 'mk',
      statusPrefix: 'mcSt',
      refreshKey: revision,
      note: onOpen == null ? l['mcCampNote'] : l['mk.camp.listNote'],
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
      rowBuilder: (context, r) => marketingRowCard(
        context,
        'mk-row-${r.id}',
        r.name,
        '${codeLabel(l, 'mcCh', r.channel)} · ${r.objective}',
        r.status,
        codeLabel(l, 'mcSt', r.status),
        [
          if (r.startsAt != null)
            '${shortDate(r.startsAt!)}${r.endsAt == null ? '' : ' – ${shortDate(r.endsAt!)}'}',
          '${l['mcCampBudget']}: ${tenge(r.budgetTotalTenge)} · ${l['mcCampSpent']}: ${tenge(r.spentTenge)}',
          '${l['mcCampViews']}: ${spaced(r.views)} · ${l['mcCampOrders']}: ${spaced(r.orders)}',
          '${l['mcCampApproval']}: ${r.approvalStatus}',
          if (onOpen != null && paidChannels.contains(r.channel))
            l['mo.gate.open'],
        ],
        onTap: onOpen == null ? null : () => onOpen!(r),
      ),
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
      rowBuilder: (context, r) => marketingRowCard(context, 'mm-row-${r.id}', r.name, '${codeLabel(l, 'mcCh', r.channel)}${r.audience == null ? '' : ' · ${l['mcAudience']}: ${r.audience}'}', r.status, codeLabel(l, 'mcSt', r.status), [
        if (r.startsAt != null) '${l['mcPlanned']}: ${dateTime(r.startsAt!)}',
        if (r.deliverable)
          '${l['mcMailSent']}: ${r.sent} · ${l['mcMailFailed']}: ${r.failed} · ${l['mcMailNoDevice']}: ${r.noDevice} · ${l['mcMailOpened']}: ${r.opened}'
        else
          '${l['mcNoMetrics']}: ${l['mcMailNotDeliverable']}',
      ]),
    );
  }
}
