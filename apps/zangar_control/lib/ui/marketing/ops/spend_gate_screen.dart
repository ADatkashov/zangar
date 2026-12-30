import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/budget_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Every blocker between a paid campaign and real spend, and the owner's spend confirmation.
class SpendGateScreen extends StatelessWidget {
  const SpendGateScreen({super.key, required this.api, required this.campaign});
  final BudgetApi api;
  final MktCampaignRow campaign;

  Future<void> _confirm(BuildContext context, VoidCallback reload) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(
      context,
      title: l['mo.gate.confirmTitle'],
      message: '${campaign.name}\n${l['mo.gate.confirmBody']} ${tenge(campaign.budgetTotalTenge)}',
      confirmLabel: l['mo.gate.confirm'],
      danger: true,
    );
    if (ok == null || !context.mounted) return;
    if (await runOps(context, () => api.confirmSpend(campaign.id, campaign.budgetTotalTenge, ''))) reload();
  }

  @override
  Widget build(BuildContext context) => OpsPage(
    title: Loc.of(context)['mo.gate.title'],
    body: OpsLoad<SpendGate>(prefix: 'gate', load: () => api.spendGate(campaign.id), builder: _body),
  );

  Widget _body(BuildContext context, SpendGate gate, VoidCallback reload) {
    final l = Loc.of(context);
    final confirmation = gate.confirmation;
    final confirmable = campaign.approvalStatus == 'approved' && campaign.status != 'ACTIVE' && campaign.budgetTotalTenge > 0;
    return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
      Text(campaign.name, style: Theme.of(context).textTheme.titleMedium),
      Text('${codeLabel(l, 'mcCh', campaign.channel)} · ${codeLabel(l, 'mcSt', campaign.status)} · ${l['mcCampBudget']}: ${tenge(campaign.budgetTotalTenge)}'),
      const SizedBox(height: ZSpace.sm),
      Align(
        alignment: Alignment.centerLeft,
        child: ZStatusBadge(
          key: const Key('gate-status'),
          kind: gate.allowed ? ZStatusKind.success : ZStatusKind.danger,
          label: l[gate.allowed ? 'mo.gate.allowed' : 'mo.gate.blocked'],
        ),
      ),
      for (final b in gate.blockers)
        ListTile(
          key: Key('gate-blocker-${b.code}'),
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.block, color: Theme.of(context).colorScheme.error),
          title: Text(codeLabel(l, 'mo.err', b.code)),
          // The server text is English; it is shown only for a code this app has no words for.
          subtitle: codeLabel(l, 'mo.err', b.code) != b.code || b.message.isEmpty ? null : Text(b.message),
        ),
      OpsTitle(l['mo.gate.confirmation']),
      if (confirmation == null)
        Text(l['mo.gate.none'])
      else
        Text('${tenge(confirmation.amount)}${confirmation.at == null ? '' : ' · ${dateTime(confirmation.at!)}'}', key: const Key('gate-confirmation')),
      if (gate.paid && confirmation == null && AccessScope.can(context, Perm.marketingSpendConfirm)) ...[
        const SizedBox(height: ZSpace.sm),
        if (confirmable)
          FilledButton(key: const Key('gate-confirm'), onPressed: () => _confirm(context, reload), child: Text(l['mo.gate.confirm']))
        else
          OpsNote(l['mo.gate.notConfirmable']),
      ],
    ]);
  }
}
