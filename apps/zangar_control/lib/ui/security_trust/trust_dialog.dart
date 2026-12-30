import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../shell/unsaved_guard.dart';
import 'trust_strings.dart';

/// Confirmation of a change with a mandatory reason (1-500 characters) and optional extra [fields]. Returns the reason,
/// or null when cancelled. Confirm stays disabled until the reason is typed and [valid] agrees.
Future<String?> showTrustDialog(
  BuildContext context, {
  required String title,
  required String confirm,
  String? body,
  List<Widget> Function(StateSetter refresh)? fields,
  bool Function()? valid,
}) => showDialog<String>(
  context: context,
  builder: (_) => UnsavedChangesGuard(
    discardResult: null,
    child: _TrustDialog(title: title, confirm: confirm, body: body, fields: fields, valid: valid),
  ),
);

class _TrustDialog extends StatefulWidget {
  const _TrustDialog({required this.title, required this.confirm, this.body, this.fields, this.valid});
  final String title;
  final String confirm;
  final String? body;
  final List<Widget> Function(StateSetter refresh)? fields;
  final bool Function()? valid;

  @override
  State<_TrustDialog> createState() => _TrustDialogState();
}

class _TrustDialogState extends State<_TrustDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final ready = _reason.text.trim().isNotEmpty && (widget.valid?.call() ?? true);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.body != null) Text(widget.body!),
              for (final field in widget.fields?.call(setState) ?? const <Widget>[]) ...[
                const SizedBox(height: ZSpace.md),
                field,
              ],
              const SizedBox(height: ZSpace.md),
              TextField(
                key: const Key('trust-reason'),
                controller: _reason,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: s['reason'], helperText: s['reasonHint'], helperMaxLines: 2),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['cancel'])),
        FilledButton(
          key: const Key('trust-confirm'),
          style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
          onPressed: ready ? () => Navigator.of(context).pop(_reason.text.trim()) : null,
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

/// Dropdown of wire codes inside a dialog or form; [labels] maps each code to its word.
class CodeField extends StatelessWidget {
  const CodeField({super.key, required this.label, required this.value, required this.labels, required this.onChanged});
  final String label;
  final String value;
  final Map<String, String> labels;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final e in labels.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
    ],
    onChanged: (v) => onChanged(v ?? value),
  );
}
