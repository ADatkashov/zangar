import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/budget_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../form_page.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'budget_forms.dart';
import 'budget_journals.dart';
import 'budget_labels.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

typedef _Data = ({BudgetReport report, List<SpendEntry> spend, List<JournalEntry> journal});

/// Plan versus actual of one month, alerts, limits and both journals.
class BudgetView extends StatefulWidget {
  const BudgetView({super.key, required this.ops});
  final MarketingOps ops;

  @override
  State<BudgetView> createState() => _BudgetViewState();
}

class _BudgetViewState extends State<BudgetView> {
  late DateTime _month = DateTime(businessNow().year, businessNow().month);

  Future<_Data> _load() async {
    final api = widget.ops.budget;
    final key = monthKey(_month);
    // One after another: the first failure is the one shown.
    final report = await api.budgets(key);
    final spend = await api.spend(key);
    final journal = await api.journal();
    return (report: report, spend: spend, journal: journal);
  }

  Future<void> _open(Widget form, VoidCallback reload) async {
    if (await pushFormPage(context, form) == true) reload();
  }

  @override
  Widget build(BuildContext context) => OpsLoad<_Data>(
    key: ValueKey(monthKey(_month)),
    prefix: 'budget',
    load: _load,
    builder: (context, d, reload) {
      final l = Loc.of(context);
      final canBudget = AccessScope.can(context, Perm.marketingBudget);
      final past = _month.isBefore(DateTime(businessNow().year, businessNow().month));
      return ListView(
        key: const Key('budget-scroll'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            OpsMonthBar(prefix: 'budget', month: _month, onChanged: (m) => setState(() => _month = m)),
            // Past months cannot be changed.
            if (canBudget && !past)
              FilledButton.icon(
                key: const Key('budget-set'),
                style: inlineButton,
                onPressed: () => _open(LimitForm(ops: widget.ops, month: monthKey(_month)), reload),
                icon: const Icon(Icons.tune),
                label: Text(l['mo.budget.set']),
              ),
            if (canBudget)
              OutlinedButton.icon(
                key: const Key('budget-spend'),
                style: inlineButton,
                onPressed: () => _open(SpendForm(ops: widget.ops), reload),
                icon: const Icon(Icons.add),
                label: Text(l['mo.budget.record']),
              ),
          ]),
          if (!d.report.adsPaidEnabled) OpsNote(l['mo.budget.adsOff']),
          OpsNote(l['mo.budget.zeroDefault']),
          for (final a in d.report.alerts) _Alert(line: a),
          OpsTitle(l['mo.budget.planFact']),
          if (d.report.lines.isEmpty) OpsEmpty(title: l['mcEmpty']) else _lines(l, d.report.lines),
          OpsNote(l[d.report.forecastUnavailableReason == null ? 'mo.budget.forecastNote' : 'mo.budget.noForecast']),
          SpendJournal(
            entries: d.spend,
            onCorrect: canBudget ? (e) => _open(SpendForm(ops: widget.ops, original: e), reload) : null,
          ),
          ChangeJournal(entries: d.journal),
        ],
      );
    },
  );

  Widget _lines(Loc l, List<BudgetLine> lines) => OpsTable(
    columns: [
      (title: l['mo.budget.scope'], flex: 26),
      (title: l['mo.budget.limit'], flex: 15),
      (title: l['mo.budget.actual'], flex: 15),
      (title: l['mo.budget.remaining'], flex: 15),
      (title: l['mo.budget.used'], flex: 14),
      (title: l['mo.budget.forecast'], flex: 15),
    ],
    rows: [
      for (final r in lines)
        (
          key: 'budget-line-${r.scope}-${r.key}',
          cells: [
            Text(scopeKeyLabel(l, r.scope, r.key)),
            Text(tenge(r.limit)),
            Text(tenge(r.actual)),
            Text(tenge(r.remaining)),
            Text(r.usedPercent == null ? '—' : '${r.usedPercent}%'),
            Text(r.forecast == null ? '—' : tenge(r.forecast!)),
          ],
          action: null,
          onTap: null,
        ),
    ],
  );
}

class _Alert extends StatelessWidget {
  const _Alert({required this.line});
  final BudgetLine line;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final exceeded = line.alert == 'exceeded';
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.xs),
      child: ZCard(
        key: Key('budget-alert-${line.scope}-${line.key}'),
        child: Wrap(spacing: ZSpace.sm, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ZStatusBadge(kind: exceeded ? ZStatusKind.danger : ZStatusKind.pending, label: l[exceeded ? 'mo.alert.exceeded' : 'mo.alert.warning']),
          Text('${scopeKeyLabel(l, line.scope, line.key)} — ${tenge(line.actual)} / ${tenge(line.limit)}'),
        ]),
      ),
    );
  }
}
