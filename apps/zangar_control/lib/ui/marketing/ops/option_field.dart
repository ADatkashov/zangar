import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/options_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../phone/phone_fields.dart';
import 'ops_load.dart';

typedef OptionLoader = Future<List<Option>> Function();

/// A picker of catalog codes shown by name: chips of the chosen ones and a searchable dialog. A code the catalog no
/// longer lists stays chosen and is shown as it is, so saving never drops it silently.
class OptionField extends StatefulWidget {
  const OptionField({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.load,
    required this.selected,
    required this.onChanged,
    this.multi = true,
    this.required = false,
    this.max = 20,
  });
  final String fieldKey;
  final String label;
  final OptionLoader load;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;
  final bool multi;
  final bool required;
  final int max;

  @override
  State<OptionField> createState() => _OptionFieldState();
}

class _OptionFieldState extends State<OptionField> {
  Map<String, String> _names = const {};
  final _field = GlobalKey<FormFieldState<List<String>>>();

  @override
  void initState() {
    super.initState();
    if (widget.selected.isNotEmpty) _loadNames();
  }

  /// Names are a convenience: the code is shown while or when the catalog cannot be read.
  Future<void> _loadNames() async {
    try {
      final options = await widget.load();
      if (mounted) setState(() => _names = {for (final o in options) o.code: o.name});
    } catch (_) {}
  }

  void _change(List<String> next) {
    _field.currentState?.didChange(next);
    widget.onChanged(next);
  }

  Future<void> _pick() async {
    final picked = await showDialog<List<Option>>(
      context: context,
      builder: (_) =>
          _OptionDialog(fieldKey: widget.fieldKey, title: widget.label, load: widget.load, selected: widget.selected, multi: widget.multi, max: widget.max),
    );
    if (picked == null || !mounted) return;
    setState(() => _names = {..._names, for (final o in picked) o.code: o.name});
    _change([for (final o in picked) o.code]);
  }

  @override
  Widget build(BuildContext context) => FormField<List<String>>(
    key: _field,
    initialValue: widget.selected,
    validator: (_) => widget.required && widget.selected.isEmpty ? Loc.of(context)['mo.required'] : null,
    builder: _input,
  );

  Widget _input(FormFieldState<List<String>> field) {
    final label = widget.required ? '${widget.label} *' : widget.label;
    final phone = PhoneForm.of(context);
    final box = InputDecorator(
      decoration: InputDecoration(labelText: phone ? null : label, errorText: field.errorText),
      child: Wrap(
        spacing: ZSpace.xs,
        runSpacing: ZSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final code in widget.selected)
            InputChip(
              key: Key('${widget.fieldKey}-chip-$code'),
              label: Text(_names[code] ?? code),
              deleteButtonTooltipMessage: Loc.of(context)['mct.clear'],
              onDeleted: () => _change([...widget.selected]..remove(code)),
            ),
          TextButton(key: Key(widget.fieldKey), style: inlineButton, onPressed: _pick, child: Text(Loc.of(context)['mk.choose'])),
        ],
      ),
    );
    return phone ? PhoneLabeled(label, child: box) : box;
  }
}

class _OptionDialog extends StatefulWidget {
  const _OptionDialog({required this.fieldKey, required this.title, required this.load, required this.selected, required this.multi, required this.max});
  final String fieldKey;
  final String title;
  final OptionLoader load;
  final List<String> selected;
  final bool multi;
  final int max;

  @override
  State<_OptionDialog> createState() => _OptionDialogState();
}

class _OptionDialogState extends State<_OptionDialog> {
  late final Set<String> _chosen = {...widget.selected};
  String _query = '';

  List<Option> _result(List<Option> all) => [for (final code in _chosen) all.where((o) => o.code == code).firstOrNull ?? (code: code, name: code)];

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    List<Option> options = const [];
    return AlertDialog(
      title: Text(widget.title),
      insetPadding: const EdgeInsets.all(ZSpace.md),
      content: SizedBox(
        width: 480,
        height: 420,
        child: OpsLoad<List<Option>>(
          prefix: '${widget.fieldKey}-options',
          compact: true,
          load: widget.load,
          builder: (context, all, _) {
            options = all;
            if (all.isEmpty) return Center(child: Text(l['mk.noOptions'], key: Key('${widget.fieldKey}-options-empty')));
            final q = _query.trim().toLowerCase();
            final found = [
              for (final o in all)
                if (q.isEmpty || '${o.name} ${o.code}'.toLowerCase().contains(q)) o,
            ];
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: Key('${widget.fieldKey}-search'),
                  decoration: InputDecoration(hintText: l['mk.search'], prefixIcon: const Icon(Icons.search), isDense: true),
                  onChanged: (v) => setState(() => _query = v),
                ),
                Flexible(
                  child: SizedBox(
                    height: 340,
                    child: ListView.builder(
                      itemCount: found.length,
                      itemBuilder: (context, i) {
                        final o = found[i];
                        final on = _chosen.contains(o.code);
                        return CheckboxListTile(
                          key: Key('${widget.fieldKey}-option-${o.code}'),
                          contentPadding: EdgeInsets.zero,
                          value: on,
                          title: Text(o.name),
                          onChanged: (v) {
                            if (!widget.multi) {
                              Navigator.pop(context, [o]);
                              return;
                            }
                            setState(() {
                              if (v == true && _chosen.length < widget.max) {
                                _chosen.add(o.code);
                              } else if (v == false) {
                                _chosen.remove(o.code);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(key: Key('${widget.fieldKey}-cancel'), style: inlineButton, onPressed: () => Navigator.pop(context), child: Text(l['mo.cancel'])),
        if (widget.multi)
          FilledButton(
            key: Key('${widget.fieldKey}-done'),
            style: inlineButton,
            onPressed: () => Navigator.pop(context, _result(options)),
            child: Text(l['mk.done']),
          ),
      ],
    );
  }
}

/// Budget and campaign dimensions use the hyphenated direction codes (`home-services`); vertical codes use `_`.
Future<List<Option>> directionOptions(OptionsApi api, String lang) async => [
  for (final v in await api.verticals(lang)) (code: v.code.replaceAll('_', '-'), name: v.name),
];
