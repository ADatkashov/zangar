import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/marketing_center_api.dart';
import '../../marketing/ops/budget_api.dart' show paidChannels;
import '../finance_v31_table.dart';
import '../localization/loc.dart';
import 'marketing_format.dart';
import 'marketing_paged_list.dart';
import 'phone/phone_list.dart';

ZStatusKind marketingStatusKind(String status) => switch (status.toLowerCase()) {
  'active' => ZStatusKind.success,
  'scheduled' => ZStatusKind.confirmed,
  'paused' || 'draft' => ZStatusKind.pending,
  'failed' || 'cancelled' => ZStatusKind.danger,
  _ => ZStatusKind.neutral,
};

ZV31Tone marketingTone(String status) => switch (marketingStatusKind(status)) {
  ZStatusKind.success => ZV31Tone.success,
  ZStatusKind.confirmed => ZV31Tone.info,
  ZStatusKind.pending => ZV31Tone.warning,
  ZStatusKind.danger => ZV31Tone.danger,
  _ => ZV31Tone.neutral,
};

Widget marketingRowCard(BuildContext context, String key, String title, String? subtitle, String status, String statusLabel, List<String> lines, {VoidCallback? onTap}) =>
    KeyedSubtree(
      key: Key(key),
      child: V31ListCard(
        title: title,
        lines: [?subtitle, ...lines],
        tag: ZV31StatusTag(statusLabel, tone: marketingTone(status)),
        onTap: onTap,
      ),
    );

/// Compact KPI wrap used above the campaign and mailing lists.
class KpiStripOf extends StatelessWidget {
  const KpiStripOf({super.key, required this.items});
  final List<(String, String, String)> items; // key, label, value

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Wrap(spacing: 12, runSpacing: 12, children: [
      for (final (k, label, value) in items)
        Container(
          key: Key(k),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: z.surface,
            borderRadius: BorderRadius.circular(z.radiusCard),
            border: Border.all(color: z.divider),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            Text(value, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          ]),
        ),
    ]);
  }
}

/// Campaigns (slot 082, Figma 127:249545) from `/campaigns/page`: budget, spend, views and orders as the server counts
/// them.
class MarketingCampaignsView extends StatelessWidget {
  const MarketingCampaignsView({
    super.key,
    required this.api,
    this.onOpen,
    this.revision = 0,
    this.actions = const [],
    this.onCreate,
  });
  final MarketingCenterApi api;

  /// The create button of the phone list; null leaves it out.
  final VoidCallback? onCreate;

  /// Opens one campaign (state, approval, spend gate); null leaves the list read only.
  final ValueChanged<MktCampaignRow>? onOpen;

  /// Changes when a campaign was created or changed, to read the list again.
  final int revision;

  /// Section actions above the list.
  final List<Widget> actions;

  static String _approval(Loc l, String status) => codeLabel(l, 'mcAppr', status);

  Widget _table(BuildContext context, List<MktCampaignRow> rows, bool withSide) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final open = onOpen;
    return V31Table(
      columns: [
        V31Column(l['mcThCampaign']),
        V31Column(l['mcCampBudget'], width: 150),
        V31Column(l['mcCampSpent'], width: 120),
        V31Column(l['mcThViews'], width: 120),
        V31Column(l['mcCampOrders'], width: 90),
        V31Column(l['mcCampApproval'], width: 170),
        V31Column(l['mcThAction'], width: 232),
      ],
      rows: [
        for (final r in rows)
          V31Row(
            key: Key('mk-row-${r.id}'),
            onTap: open == null ? null : () => open(r),
            cells: [
              V31Cell(r.name, strong: true, sub: [
                '${codeLabel(l, 'mcCh', r.channel)} · ${r.objective} · ${codeLabel(l, 'mcSt', r.status)}',
                if (r.startsAt != null) '${shortDate(r.startsAt!)}${r.endsAt == null ? '' : ' – ${shortDate(r.endsAt!)}'}',
              ].join('\n')),
              V31Cell(tenge(r.budgetTotalTenge)),
              V31Cell(tenge(r.spentTenge)),
              V31Cell(spaced(r.views)),
              V31Cell(spaced(r.orders)),
              ZV31StatusTag(
                _approval(l, r.approvalStatus),
                tone: switch (r.approvalStatus) {
                  'approved' => ZV31Tone.success,
                  'pending' => ZV31Tone.warning,
                  'rejected' => ZV31Tone.danger,
                  _ => ZV31Tone.neutral,
                },
              ),
              open != null && paidChannels.contains(r.channel)
                  ? Text(l['mo.gate.open'], style: ZV31Text.label.copyWith(color: z.primary))
                  : const SizedBox.shrink(),
            ],
          ),
      ],
    );
  }

  List<String> _numbers(Loc l, MktCampaignRow r) => [
    if (r.startsAt != null) '${shortDate(r.startsAt!)}${r.endsAt == null ? '' : ' – ${shortDate(r.endsAt!)}'}',
    '${l['mcCampBudget']}: ${tenge(r.budgetTotalTenge)} · ${l['mcCampSpent']}: ${tenge(r.spentTenge)}',
    '${l['mcCampViews']}: ${spaced(r.views)} · ${l['mcCampOrders']}: ${spaced(r.orders)}',
    // The server's code for a campaign never sent is not among the list's approval words.
    '${l['mcCampApproval']}: ${r.approvalStatus == 'not_submitted' ? l['mk.approval.not_submitted'] : _approval(l, r.approvalStatus)}',
  ];

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return MarketingPagedList<MktCampaignRow>(
      keyPrefix: 'mk',
      statusPrefix: 'mcSt',
      refreshKey: revision,
      actions: actions,
      table: _table,
      tableWidth: 1100,
      note: onOpen == null ? l['mcCampNote'] : l['mk.camp.listNote'],
      noteOnTop: true,
      phone: MktPhoneList<MktCampaignRow>(
        createKey: const Key('mkt-create-campaign'),
        createLabel: l['mk.camp.create'],
        onCreate: onCreate,
        row: (context, r) => PhoneListRow(
          key: Key('mk-row-${r.id}'),
          title: r.name,
          lines: [
            '${codeLabel(l, 'mcCh', r.channel)} · ${codeLabel(l, 'mk.obj', r.objective)} · ${codeLabel(l, 'mcSt', r.status)}',
            if (onOpen == null) ..._numbers(l, r),
          ],
          onTap: onOpen == null ? null : () => onOpen!(r),
        ),
      ),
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
          ..._numbers(l, r),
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
