import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../localization/loc.dart';
import 'ops_load.dart';

/// Body of a create form opened with `pushFormPage`: validates, submits once at a time, shows the server's refusal
/// and pops `true` on success.
class OpsForm extends StatefulWidget {
  const OpsForm({super.key, required this.title, required this.children, required this.submit, required this.submitLabel});
  final String title;
  final List<Widget> children;
  final Future<void> Function() submit;
  final String submitLabel;

  @override
  State<OpsForm> createState() => _OpsFormState();
}

class _OpsFormState extends State<OpsForm> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final l = Loc.of(context);
    try {
      await widget.submit();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = opsFailure(l, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(ZSpace.md),
    child: Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: Text(widget.title, style: Theme.of(context).textTheme.titleLarge)),
        for (final c in widget.children) Padding(padding: const EdgeInsets.only(top: ZSpace.sm), child: c),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: Semantics(liveRegion: true, child: Text(_error!, key: const Key('ops-form-error'), style: TextStyle(color: Theme.of(context).colorScheme.error))),
          ),
        const SizedBox(height: ZSpace.md),
        FilledButton(key: const Key('ops-submit'), onPressed: _busy ? null : _submit, child: Text(widget.submitLabel)),
      ]),
    ),
  );
}

/// Required or optional text input of [OpsForm].
Widget opsField(Loc l, String key, TextEditingController c, String label, {bool required = false, int min = 0, int? max, int lines = 1, TextInputType? keyboard, String? Function(String)? check}) =>
    TextFormField(
      key: Key(key),
      controller: c,
      maxLength: max,
      maxLines: lines,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: required ? '$label *' : label),
      validator: (v) {
        final text = (v ?? '').trim();
        if (text.isEmpty) return required ? l['mo.required'] : null;
        if (text.length < min) return l['mo.tooShort'];
        return check?.call(text);
      },
    );

/// Dropdown of server codes. With [noneLabel] an empty choice is offered.
Widget opsSelect(String key, String label, String? value, Map<String, String> values, ValueChanged<String?> onChanged, {String? noneLabel}) =>
    DropdownButtonFormField<String>(
      key: Key(key),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        if (noneLabel != null) DropdownMenuItem(value: '', child: Text(noneLabel, overflow: TextOverflow.ellipsis)),
        for (final e in values.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: onChanged,
    );

bool isIsoDate(String v) {
  final d = DateTime.tryParse(v);
  return d != null && isoDate(d) == v;
}

String isoDate(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
