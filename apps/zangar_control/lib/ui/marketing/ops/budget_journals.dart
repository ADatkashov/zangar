import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/budget_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'budget_labels.dart';
import 'ops_widgets.dart';

/// Append-only spend entries; a mistake is fixed by a correcting entry, never by editing.
class SpendJournal extends StatelessWidget {
  const SpendJournal({super.key, required this.entries, this.onCorrect});
  final List<SpendEntry> entries;
  final ValueChanged<SpendEntry>? onCorrect;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OpsTitle(l['mo.spend.title']),
      if (entries.isEmpty)
        OpsEmpty(key: const Key('spend-empty'), title: l['mo.spend.empty'])
      else
        OpsTable(
          actionWidth: onCorrect == null ? 0 : 140,
          columns: [
            (title: l['mo.date'], flex: 12),
            (title: l['mo.amount'], flex: 14),
            (title: l['mo.channel'], flex: 14),
            (title: l['mo.cityService'], flex: 18),
            (title: l['mo.spend.source'], flex: 30),
          ],
          rows: [
            for (final e in entries)
              (
                key: 'spend-${e.id}',
                cells: [
                  Text(e.spentOn),
                  Text(tenge(e.amount)),
                  Text(codeLabel(l, 'mcCh', e.channel)),
                  Text([?e.city, ?e.service].join(' · ')),
                  Text([
                    '№${e.id}',
                    if (e.correctsId != null) '${l['mo.spend.corrects']} №${e.correctsId}',
                    codeLabel(l, 'mo.src', e.source),
                    e.sourceNote,
                  ].join(' · ')),
                ],
                action: onCorrect == null || e.correctsId != null
                    ? null
                    : TextButton(key: Key('spend-correct-${e.id}'), style: inlineButton, onPressed: () => onCorrect!(e), child: Text(l['mo.spend.correct'])),
                onTap: null,
              ),
          ],
        ),
    ]);
  }
}

/// Journal of limit changes, confirmations and emergency stop switches.
class ChangeJournal extends StatelessWidget {
  const ChangeJournal({super.key, required this.entries});
  final List<JournalEntry> entries;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OpsTitle(l['mo.journal.title']),
      if (entries.isEmpty)
        OpsEmpty(title: l['mcEmpty'])
      else
        OpsTable(
          columns: [
            (title: l['mo.date'], flex: 16),
            (title: l['mo.journal.action'], flex: 22),
            (title: l['mo.budget.scope'], flex: 24),
            (title: l['mo.amount'], flex: 18),
            (title: l['mo.note'], flex: 24),
          ],
          rows: [
            for (final (i, e) in entries.indexed)
              (
                key: 'journal-$i',
                cells: [
                  Text(e.at == null ? '' : dateTime(e.at!)),
                  Text(codeLabel(l, 'mo.act', e.action)),
                  Text([if (e.scope != null) scopeKeyLabel(l, e.scope!, e.key ?? ''), ?e.month].join(' · ')),
                  Text(e.newAmount == null ? '—' : [if (e.oldAmount != null) tenge(e.oldAmount!), tenge(e.newAmount!)].join(' → ')),
                  Text(e.note ?? ''),
                ],
                action: null,
                onTap: null,
              ),
          ],
        ),
    ]);
  }
}
