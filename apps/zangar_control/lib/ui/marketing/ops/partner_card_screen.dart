import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/partner_leads_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';
import 'partner_dialogs.dart';
import 'partner_stage.dart';

/// One lead with its contacts, histories, stage change, contact log and erasure.
class PartnerCardScreen extends StatelessWidget {
  const PartnerCardScreen({super.key, required this.api, required this.id});
  final PartnerLeadsApi api;
  final String id;

  Future<void> _move(BuildContext context, LeadDetail d, VoidCallback reload) async {
    final r = await showDialog<(String, String?)>(context: context, builder: (_) => StageDialog(current: d.lead.stage));
    if (r == null || !context.mounted) return;
    if (await runOps(context, () => api.move(id, r.$1, r.$2))) reload();
  }

  Future<void> _contact(BuildContext context, VoidCallback reload) async {
    final r = await showDialog<(String, String)>(context: context, builder: (_) => const ContactDialog());
    if (r == null || !context.mounted) return;
    if (await runOps(context, () => api.logContact(id, r.$1, r.$2))) reload();
  }

  Future<void> _erase(BuildContext context, VoidCallback reload) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(context, title: l['mo.lead.erase'], message: l['mo.lead.eraseBody'], confirmLabel: l['mo.lead.erase'], danger: true);
    if (ok == null || !context.mounted) return;
    if (await runOps(context, () => api.erase(id))) reload();
  }

  @override
  Widget build(BuildContext context) => OpsPage(
    title: Loc.of(context)['mo.lead.card'],
    body: OpsLoad<LeadDetail>(prefix: 'card', load: () => api.detail(id), builder: _body),
  );

  Widget _body(BuildContext context, LeadDetail d, VoidCallback reload) {
    final l = Loc.of(context);
    final lead = d.lead;
    return ListView(key: const Key('card-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
      Text(lead.erased ? l['mo.lead.erased'] : lead.organisation ?? lead.contact ?? '', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: ZSpace.xs),
      Align(alignment: Alignment.centerLeft, child: ZStatusBadge(key: const Key('card-stage'), kind: leadStageKind(lead.stage), label: l['mo.stage.${lead.stage}'])),
      ..._facts(l, d),
      if (!lead.erased) ...[
        const SizedBox(height: ZSpace.sm),
        Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
          FilledButton(key: const Key('card-stage-change'), style: inlineButton, onPressed: () => _move(context, d, reload), child: Text(l['mo.lead.changeStage'])),
          OutlinedButton(key: const Key('card-contact'), style: inlineButton, onPressed: () => _contact(context, reload), child: Text(l['mo.lead.logContact'])),
          TextButton(
            key: const Key('card-erase'),
            style: inlineButton.copyWith(foregroundColor: WidgetStatePropertyAll(Theme.of(context).colorScheme.error)),
            onPressed: () => _erase(context, reload),
            child: Text(l['mo.lead.erase']),
          ),
        ]),
      ],
      OpsTitle(l['mo.lead.contacts']),
      if (d.contacts.isEmpty) Text(l['mo.lead.noContacts']),
      for (final c in d.contacts)
        Text('${c.at == null ? '' : dateTime(c.at!)} · ${codeLabel(l, 'mo.cch', c.channel)} · ${codeLabel(l, 'mo.out', c.outcome)}'),
      OpsTitle(l['mo.lead.history']),
      for (final h in d.stages)
        Text(
          '${h.at == null ? '' : dateTime(h.at!)} · ${h.from == null ? '' : '${l['mo.stage.${h.from}']} → '}${l['mo.stage.${h.to}']}'
          '${h.lostReason == null ? '' : ' · ${codeLabel(l, 'mo.lost', h.lostReason!)}'}',
        ),
    ]);
  }

  List<Widget> _facts(Loc l, LeadDetail d) {
    final lead = d.lead;
    Widget line(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(top: 4), child: SelectableText('${l[label]}: $value'));
    final s = d.suggestion;
    return [
      if (d.lostReason != null) line('mo.lead.lostReason', codeLabel(l, 'mo.lost', d.lostReason!)),
      line('mo.lead.type', codeLabel(l, 'mo.ltype', lead.type)),
      line('mo.direction', codeLabel(l, 'mo.dir', lead.direction)),
      line('mo.scope.city', lead.city),
      line('mo.lead.source', codeLabel(l, 'mo.lsrc', lead.source)),
      line('mo.lead.contactName', lead.contact),
      line('mo.lead.phone', d.phone),
      line('mo.lead.email', d.email),
      line('mo.lead.consent', d.consentNote),
      line('mo.lead.next', [?lead.nextAction, ?lead.nextActionDue].join(' · ')),
      line('mo.lead.retention', lead.retentionUntil),
      if (s?.stage != null && s!.differs)
        OpsNote('${l['mo.lead.suggested']}: ${l['mo.stage.${s.stage}']}')
      else if (s?.unavailableReason != null)
        OpsNote('${l['mo.lead.noSuggestion']}: ${codeLabel(l, 'mo.why', s!.unavailableReason!)}'),
    ];
  }
}
