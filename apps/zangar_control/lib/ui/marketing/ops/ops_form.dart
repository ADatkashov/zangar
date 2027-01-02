import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../dispute_v31.dart' show v31Scope;
import '../../localization/loc.dart';
import '../phone/phone_fields.dart';
import '../phone/phone_parts.dart';
import 'ops_load.dart';

/// Body of a create form opened with `pushFormPage`: validates, submits once at a time, shows the server's refusal
/// and pops `true` on success.
class OpsForm extends StatefulWidget {
  const OpsForm({super.key, required this.title, required this.children, required this.submit, required this.submitLabel, this.phoneFrame = false});
  final String title;
  final List<Widget> children;
  final Future<void> Function() submit;
  final String submitLabel;

  /// A phone draws the form of the V3.1 frames: the title is the page's bar, labels stand above the fields.
  final bool phoneFrame;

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
  Widget build(BuildContext context) => widget.phoneFrame && marketingPhone(context)
      ? v31Scope((context) => PhoneForm(child: _body(context, phone: true)))
      : _body(context, phone: false);

  Widget _body(BuildContext context, {required bool phone}) => SingleChildScrollView(
    padding: phone ? phoneBodyPadding : const EdgeInsets.all(ZSpace.md),
    child: Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!phone) Semantics(header: true, child: Text(widget.title, style: Theme.of(context).textTheme.titleLarge)),
        for (final c in widget.children) Padding(padding: EdgeInsets.only(top: phone ? 8 : ZSpace.sm), child: c),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: Semantics(liveRegion: true, child: Text(_error!, key: const Key('ops-form-error'), style: TextStyle(color: Theme.of(context).colorScheme.error))),
          ),
        SizedBox(height: phone ? 8 : ZSpace.md),
        if (phone) ...[
          PhoneButton(widget.submitLabel, buttonKey: const Key('ops-submit'), onPressed: _busy ? null : _submit),
          const SizedBox(height: 8),
          PhoneButton(Loc.of(context)['mo.cancel'], primary: false, onPressed: _busy ? null : () => Navigator.of(context).maybePop(false)),
        ] else
          FilledButton(key: const Key('ops-submit'), onPressed: _busy ? null : _submit, child: Text(widget.submitLabel)),
      ]),
    ),
  );
}

/// [build] gets the decoration of a field: its own label, or on a phone form the label above it.
Widget _labeled(String label, Widget Function(InputDecoration decoration, TextStyle? style) build) => Builder(
  builder: (context) => PhoneForm.of(context)
      ? PhoneLabeled(label, child: build(const InputDecoration(contentPadding: phoneFieldPadding), phoneValueStyle(context)))
      : build(InputDecoration(labelText: label), null),
);

/// Required or optional text input of [OpsForm].
Widget opsField(Loc l, String key, TextEditingController c, String label, {bool required = false, int min = 0, int? max, int lines = 1, TextInputType? keyboard, String? Function(String)? check}) =>
    _labeled(
      required ? '$label *' : label,
      (decoration, style) => TextFormField(
        key: Key(key),
        style: style,
        controller: c,
        maxLength: max,
        maxLines: lines,
        keyboardType: keyboard,
        decoration: decoration,
        validator: (v) {
          final text = (v ?? '').trim();
          if (text.isEmpty) return required ? l['mo.required'] : null;
          if (text.length < min) return l['mo.tooShort'];
          return check?.call(text);
        },
      ),
    );

/// Dropdown of server codes. With [noneLabel] an empty choice is offered.
Widget opsSelect(String key, String label, String? value, Map<String, String> values, ValueChanged<String?> onChanged, {String? noneLabel}) =>
    _labeled(
      label,
      (decoration, style) => DropdownButtonFormField<String>(
        key: Key(key),
        style: style,
        initialValue: value,
        isExpanded: true,
        decoration: decoration,
        items: [
          if (noneLabel != null) DropdownMenuItem(value: '', child: Text(noneLabel, overflow: TextOverflow.ellipsis)),
          for (final e in values.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: onChanged,
      ),
    );

bool isIsoDate(String v) {
  final d = DateTime.tryParse(v);
  return d != null && isoDate(d) == v;
}

String isoDate(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
