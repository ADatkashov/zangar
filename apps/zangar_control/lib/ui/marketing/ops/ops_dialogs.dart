import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../phone/phone_fields.dart';
import '../phone/phone_parts.dart';

/// Confirmation of an action. With [askReason] the confirm button needs a non-empty reason, returned as the result;
/// without it the result is an empty string. [noteLabel] offers an optional note instead. Null when cancelled.
Future<String?> opsConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool askReason = false,
  String? noteLabel,
  bool danger = false,
  bool phoneFrame = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ConfirmDialog(title: title, message: message, confirmLabel: confirmLabel, askReason: askReason, noteLabel: noteLabel, danger: danger, phoneFrame: phoneFrame),
);

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({required this.title, required this.message, required this.confirmLabel, required this.askReason, required this.noteLabel, required this.danger, required this.phoneFrame});
  final String title;
  final String message;
  final String confirmLabel;
  final bool askReason;
  final String? noteLabel;
  final bool danger;

  /// A phone shows the dialog of the V3.1 frames.
  final bool phoneFrame;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final scheme = Theme.of(context).colorScheme;
    final ready = !widget.askReason || _reason.text.trim().isNotEmpty;
    final noted = widget.askReason || widget.noteLabel != null;
    final phone = widget.phoneFrame && marketingPhone(context);
    final note = widget.noteLabel ?? l['mo.reason'];
    final field = TextField(
      key: const Key('ops-reason'),
      controller: _reason,
      maxLength: 300,
      autofocus: !phone,
      decoration: phone ? const InputDecoration(counterText: '', contentPadding: phoneFieldPadding) : InputDecoration(labelText: note),
      onChanged: (_) => setState(() {}),
    );
    if (phone) {
      return PhoneDialog(
        title: widget.title,
        message: widget.message,
        fields: [if (noted) PhoneLabeled(note, child: field)],
        action: PhoneButton(widget.confirmLabel, buttonKey: const Key('ops-confirm'), onPressed: ready ? () => Navigator.pop(context, _reason.text.trim()) : null),
        back: PhoneButton(l['mo.cancel'], buttonKey: const Key('ops-cancel'), primary: false, onPressed: () => Navigator.pop(context)),
      );
    }
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.message),
          if (noted) ...[
            const SizedBox(height: ZSpace.sm),
            field,
          ],
        ]),
      ),
      actions: [
        TextButton(key: const Key('ops-cancel'), style: inlineButton, onPressed: () => Navigator.pop(context), child: Text(l['mo.cancel'])),
        FilledButton(
          key: const Key('ops-confirm'),
          style: widget.danger && ready
              ? inlineButton.copyWith(backgroundColor: WidgetStatePropertyAll(scheme.error), foregroundColor: WidgetStatePropertyAll(scheme.onError))
              : inlineButton,
          onPressed: ready ? () => Navigator.pop(context, _reason.text.trim()) : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
