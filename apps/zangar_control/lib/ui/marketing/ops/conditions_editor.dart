import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/options_api.dart';
import '../../../marketing/ops/rule_fields.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'option_field.dart';
import 'ops_form.dart';
import 'ops_widgets.dart';

class _Row {
  _Row(this.field, this.op, {String number = '', List<String> codes = const []}) : number = TextEditingController(text: number), codes = [...codes];
  String field;
  String op;
  final TextEditingController number;
  List<String> codes;
}

/// The rows of the rule editor. [value] is what goes to the server.
class ConditionsController {
  ConditionsController([List<RuleCondition> initial = const []])
    : _rows = [
        for (final c in initial)
          _Row(c.field, c.op, number: c.value is List ? '' : '${c.value}', codes: c.value is List ? (c.value as List).cast<String>() : const []),
      ];

  final List<_Row> _rows;

  /// Drops the conditions a new subject does not have.
  void keepOnly(String subject) => _rows.removeWhere((r) => !ruleFields(subject).contains(r.field));

  bool get valid => _rows.every((r) => listFields.contains(r.field) ? r.codes.isNotEmpty : _number(r) != null);

  int? _number(_Row r) {
    final n = int.tryParse(r.number.text.trim());
    return n == null || n < 0 || n > ruleMax(r.field) ? null : n;
  }

  List<RuleCondition> get value => [for (final r in _rows) (field: r.field, op: r.op, value: listFields.contains(r.field) ? r.codes : (_number(r) ?? 0))];

  void dispose() {
    for (final r in _rows) {
      r.number.dispose();
    }
  }
}

/// Conditions that all must hold; [subject] decides which fields exist (audience or automation subject).
class ConditionsEditor extends StatefulWidget {
  const ConditionsEditor({super.key, required this.controller, required this.subject, required this.options, this.onChanged});
  final ConditionsController controller;
  final String subject;
  final OptionsApi options;
  final VoidCallback? onChanged;

  @override
  State<ConditionsEditor> createState() => _ConditionsEditorState();
}

class _ConditionsEditorState extends State<ConditionsEditor> {
  void _changed(VoidCallback change) {
    setState(change);
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final rows = widget.controller._rows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        OpsTitle(l['mk.conditions']),
        if (rows.isEmpty) OpsNote(l['mk.noConditions']),
        for (final (i, r) in rows.indexed) _row(l, i, r),
        if (rows.length < maxConditions)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('cond-add'),
              style: inlineButton,
              onPressed: () {
                final field = ruleFields(widget.subject).first;
                _changed(() => rows.add(_Row(field, ruleOps(field).first)));
              },
              icon: const Icon(Icons.add),
              label: Text(l['mk.addCondition']),
            ),
          ),
      ],
    );
  }

  Widget _row(Loc l, int i, _Row r) => Padding(
    key: ObjectKey(r),
    padding: const EdgeInsets.only(bottom: ZSpace.sm),
    child: ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: opsSelect(
                  'cond-field-$i',
                  l['mk.field'],
                  r.field,
                  {for (final f in ruleFields(widget.subject)) f: codeLabel(l, 'mk.f', f)},
                  (v) => _changed(() {
                    r.field = v!;
                    r.op = ruleOps(v).first;
                    r.number.clear();
                    r.codes = [];
                  }),
                ),
              ),
              IconButton(
                key: Key('cond-remove-$i'),
                tooltip: l['mk.removeCondition'],
                onPressed: () => _changed(() {
                  widget.controller._rows.remove(r);
                  r.number.dispose();
                }),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          if (listFields.contains(r.field))
            OptionField(
              key: ValueKey('${r.field}-$i'),
              fieldKey: 'cond-value-$i',
              label: l['mk.anyOf'],
              required: true,
              load: _loader(l, r.field),
              selected: r.codes,
              onChanged: (v) => _changed(() => r.codes = v),
            )
          else ...[
            opsSelect('cond-op-$i', l['mk.operator'], r.op, {for (final o in ruleOps(r.field)) o: l['mk.op.$o']}, (v) => _changed(() => r.op = v!)),
            const SizedBox(height: ZSpace.xs),
            opsField(
              l,
              'cond-value-$i',
              r.number,
              l['mk.value'],
              required: true,
              keyboard: TextInputType.number,
              check: (v) {
                final n = int.tryParse(v);
                return n == null || n < 0 || n > ruleMax(r.field) ? l['mo.amountInvalid'] : null;
              },
            ),
          ],
        ],
      ),
    ),
  );

  OptionLoader _loader(Loc l, String field) => switch (field) {
    'city' => () => widget.options.cities(l.lang),
    'direction' => () => widget.options.verticals(l.lang),
    'status' => () async => [for (final v in statusValues) (code: v, name: l['mk.status.$v'])],
    _ => () async => [for (final v in roleValues) (code: v, name: l['mk.role.$v'])],
  };
}
