import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/service_editor_api.dart';
import '../admins/admin_parts.dart' show inlineButton;
import '../localization/loc.dart';

const kMaxServiceAttributes = 30;
final _codePattern = RegExp(r'^[a-z][a-z0-9_]{1,39}$');

class _AttrRow {
  _AttrRow(String code, String value)
    : code = TextEditingController(text: code),
      value = TextEditingController(text: value);
  final TextEditingController code;
  final TextEditingController value;
}

/// Editable attribute set of one service (slot 060). Mirrors the server limits: at most 30 rows, unique codes
/// `[a-z][a-z0-9_]{1,39}`, values 1-200 characters.
class ServiceAttributesModel extends ChangeNotifier {
  ServiceAttributesModel([List<ServiceAttribute> initial = const []]) {
    _baseline = _signature(initial);
    for (final a in initial) {
      _rows.add(_AttrRow(a.code, a.value));
    }
  }

  final _rows = <_AttrRow>[];
  late String _baseline;

  static String _signature(List<ServiceAttribute> items) =>
      items.map((a) => '${a.code}=${a.value}').join('\n');

  int get length => _rows.length;
  bool get canAdd => _rows.length < kMaxServiceAttributes;

  List<ServiceAttribute> get items => [
    for (final r in _rows)
      ServiceAttribute(code: r.code.text.trim(), value: r.value.text.trim()),
  ];

  bool get changed => _signature(items) != _baseline;

  bool codeValid(int i) {
    final code = _rows[i].code.text.trim();
    if (!_codePattern.hasMatch(code)) return false;
    return !_rows.indexed.any((e) => e.$1 != i && e.$2.code.text.trim() == code);
  }

  bool valueValid(int i) {
    final v = _rows[i].value.text.trim();
    return v.isNotEmpty && v.length <= 200;
  }

  bool get valid => [
    for (var i = 0; i < _rows.length; i++) codeValid(i) && valueValid(i),
  ].every((ok) => ok);

  void markSaved() => _baseline = _signature(items);

  void add() {
    if (!canAdd) return;
    _rows.add(_AttrRow('', ''));
    notifyListeners();
  }

  void removeAt(int i) {
    final r = _rows.removeAt(i);
    r.code.dispose();
    r.value.dispose();
    notifyListeners();
  }

  void touch() => notifyListeners();

  @override
  void dispose() {
    for (final r in _rows) {
      r.code.dispose();
      r.value.dispose();
    }
    super.dispose();
  }
}

/// The attributes card of the service editor.
class ServiceAttributesCard extends StatelessWidget {
  const ServiceAttributesCard({super.key, required this.model, required this.editable, required this.onChanged});
  final ServiceAttributesModel model;
  final bool editable;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l['seAttributes'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          if (model.length == 0)
            Text(l['seAttrEmpty'], key: const Key('se-attr-empty'), style: t.bodyMedium?.copyWith(color: z.muted)),
          for (var i = 0; i < model.length; i++) _row(context, l, i),
          const SizedBox(height: ZSpace.xs),
          if (editable)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const Key('se-attr-add'),
                style: inlineButton,
                onPressed: model.canAdd
                    ? () {
                        model.add();
                        onChanged();
                      }
                    : null,
                icon: const Icon(Icons.add),
                label: Text(l['seAttrAdd']),
              ),
            ),
          if (!model.canAdd)
            Text(l['seAttrLimit'], key: const Key('se-attr-limit'), style: t.bodySmall?.copyWith(color: z.muted)),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Loc l, int i) {
    final r = model._rows[i];
    final bad = !model.codeValid(i) || !model.valueValid(i);
    void changed(String _) {
      model.touch();
      onChanged();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final code = TextField(
                key: Key('se-attr-code-$i'),
                controller: r.code,
                readOnly: !editable,
                maxLength: 40,
                onChanged: changed,
                decoration: InputDecoration(labelText: l['seAttrCode'], isDense: true, counterText: ''),
              );
              final value = TextField(
                key: Key('se-attr-value-$i'),
                controller: r.value,
                readOnly: !editable,
                maxLength: 200,
                onChanged: changed,
                decoration: InputDecoration(labelText: l['seAttrValue'], isDense: true, counterText: ''),
              );
              final remove = editable
                  ? IconButton(
                      key: Key('se-attr-remove-$i'),
                      tooltip: l['seAttrRemove'],
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () {
                        model.removeAt(i);
                        onChanged();
                      },
                    )
                  : const SizedBox.shrink();
              if (box.maxWidth >= 420) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: code),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(flex: 3, child: value),
                    remove,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  code,
                  const SizedBox(height: ZSpace.xs),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: value), remove]),
                ],
              );
            },
          ),
          if (bad)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                !model.codeValid(i) ? l['seAttrCodeBad'] : l['seAttrValueBad'],
                key: Key('se-attr-error-$i'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).danger),
              ),
            ),
        ],
      ),
    );
  }
}
