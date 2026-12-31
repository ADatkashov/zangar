import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/budget_api.dart' show paidChannels;
import '../../../marketing/ops/campaigns_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../../marketing/ops/ops_http.dart' show opsTime;
import '../../admins/admin_parts.dart' show inlineButton;
import '../../form_page.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import '../marketing_lists.dart' show marketingStatusKind;
import 'campaign_form.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';
import 'spend_gate_screen.dart';

typedef _Loaded = ({Campaign campaign, List<CampaignEvent> history});

/// One campaign: its settings, the approval and lifecycle steps its state and the operator's permissions allow, and its
/// history. The server stays the authority on every transition.
class CampaignDetailScreen extends StatelessWidget {
  const CampaignDetailScreen({super.key, required this.ops, required this.row});
  final MarketingOps ops;
  final MktCampaignRow row;

  @override
  Widget build(BuildContext context) => OpsPage(
    title: row.name,
    body: OpsLoad<_Loaded>(
      prefix: 'campaign-detail',
      load: () async => (campaign: await ops.campaigns.get(row.id), history: await ops.campaigns.history(row.id)),
      builder: _body,
    ),
  );

  Widget _body(BuildContext context, _Loaded d, VoidCallback reload) {
    final l = Loc.of(context);
    final c = d.campaign;
    Widget line(String label, String? value) =>
        value == null || value.isEmpty ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(top: 4), child: SelectableText('$label: $value'));
    // Midnight reads as a whole day; an end at midnight belongs to the day before.
    String? when(String? iso, {bool end = false}) {
      final at = opsTime(iso);
      if (at == null) return null;
      if (at.hour != 0 || at.minute != 0) return dateTime(at);
      return shortDate(end ? at.subtract(const Duration(days: 1)) : at);
    }

    final creative = c.creative['title'];
    return ListView(
      key: const Key('campaign-detail-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Wrap(
          spacing: ZSpace.xs,
          runSpacing: ZSpace.xs,
          children: [
            ZStatusBadge(key: const Key('campaign-status'), kind: marketingStatusKind(c.status), label: codeLabel(l, 'mcSt', c.status)),
            ZStatusBadge(key: const Key('campaign-approval'), kind: ZStatusKind.neutral, label: codeLabel(l, 'mk.approval', c.approvalStatus)),
          ],
        ),
        line(l['mk.objective'], codeLabel(l, 'mk.obj', c.objective)),
        line(l['mo.channel'], codeLabel(l, 'mcCh', c.channel)),
        line(l['mk.recipients'], codeLabel(l, 'mau', (c.audience['recipients'] as String?) ?? 'CLIENT')),
        if (c.audience['automation'] == true) line(l['mk.camp.automation'], l['mk.yes']),
        line(l['mk.camp.segment'], c.audience['segmentId'] as String?),
        line(l['mct.serviceList'], c.services.join(', ')),
        line(l['mct.cityList'], c.cities.join(', ')),
        line(l['mk.camp.from'], when(c.startsAt)),
        line(l['mk.camp.to'], when(c.endsAt, end: true)),
        line(l['mk.camp.budgetTotal'], tenge(c.budgetTotalTenge)),
        line(l['mk.camp.budgetDaily'], tenge(c.budgetDailyTenge)),
        line(l['mk.camp.link'], c.landingDeepLink),
        line(l['mct.title'], creative is Map ? creative[l.lang]?.toString() : creative?.toString()),
        line(l['mk.camp.failure'], c.failureReason),
        const SizedBox(height: ZSpace.sm),
        _actions(context, c, reload),
        OpsTitle(l['mk.camp.history']),
        for (final e in d.history)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${codeLabel(l, 'mk.event', e.action)} · ${codeLabel(l, 'mcSt', e.toStatus)}'),
            subtitle: Text([if (e.at != null) dateTime(e.at!), e.actor, ?e.note].join(' · ')),
          ),
      ],
    );
  }

  Widget _actions(BuildContext context, Campaign c, VoidCallback reload) {
    final l = Loc.of(context);
    final write = AccessScope.can(context, Perm.marketingWrite);
    final review = AccessScope.can(context, Perm.marketingApprove) && c.approvalStatus == 'pending';
    final approved = c.approvalStatus == 'approved';
    final dated = c.startsAt != null && c.endsAt != null;
    final acts = <String>[
      if (c.status == 'DRAFT' && approved && dated) 'schedule',
      if (c.status == 'SCHEDULED' && approved) 'launch',
      if (c.status == 'ACTIVE') 'pause',
      if (c.status == 'PAUSED' && approved) 'resume',
      if (c.status == 'ACTIVE' || c.status == 'PAUSED') 'complete',
      if (c.status == 'DRAFT' || c.status == 'SCHEDULED' || c.status == 'PAUSED') 'cancel',
      if (c.status == 'COMPLETED' || c.status == 'CANCELLED' || c.status == 'FAILED') 'archive',
    ];
    Widget button(String key, String label, VoidCallback onPressed) =>
        OutlinedButton(key: Key(key), style: inlineButton, onPressed: onPressed, child: Text(label));
    Future<void> run(Future<void> Function() action) async {
      await runOps(context, action);
      reload();
    }

    Future<void> confirmed(String key, Future<void> Function(String note) action, {bool note = false}) async {
      final reason = await opsConfirm(
        context,
        title: l['mk.act.$key'],
        message: l['mk.act.${key}Body'],
        confirmLabel: l['mk.act.$key'],
        noteLabel: note ? l['mct.noteOptional'] : null,
      );
      if (reason == null || !context.mounted) return;
      await run(() => action(reason));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (write && c.status == 'DRAFT' && !dated) OpsNote(l['mk.camp.needPeriod']),
        Wrap(
          spacing: ZSpace.xs,
          runSpacing: ZSpace.xs,
          children: [
            if (write && c.status == 'DRAFT' && dated && c.approvalStatus != 'pending' && !approved)
              button('campaign-submit', l['mk.act.submit'], () => confirmed('submit', (_) => ops.campaigns.submit(c.id))),
            if (review)
              button(
                'campaign-approve',
                l['mk.act.approve'],
                () => confirmed('approve', (n) => ops.campaigns.decide(c.id, approve: true, note: n), note: true),
              ),
            if (review)
              button('campaign-reject', l['mk.act.reject'], () => confirmed('reject', (n) => ops.campaigns.decide(c.id, approve: false, note: n), note: true)),
            if (write)
              for (final a in acts) button('campaign-$a', l['mk.act.$a'], () => confirmed(a, (_) => ops.campaigns.act(c.id, a))),
            if (write && c.status == 'DRAFT')
              button('campaign-edit', l['mct.edit'], () async {
                if (await pushFormPage(context, CampaignForm(ops: ops, campaign: c)) == true) reload();
              }),
            if (write) button('campaign-duplicate', l['mk.act.duplicate'], () => confirmed('duplicate', (_) => ops.campaigns.duplicate(c.id))),
            if (paidChannels.contains(c.channel))
              button(
                'campaign-gate',
                l['mo.gate.open'],
                () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => SpendGateScreen(api: ops.budget, campaign: row),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
