import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';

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
}) => showDialog<String>(
  context: context,
  builder: (_) => _ConfirmDialog(title: title, message: message, confirmLabel: confirmLabel, askReason: askReason, noteLabel: noteLabel, danger: danger),
);

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({required this.title, required this.message, required this.confirmLabel, required this.askReason, required this.noteLabel, required this.danger});
  final String title;
  final String message;
  final String confirmLabel;
  final bool askReason;
  final String? noteLabel;
  final bool danger;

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
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.message),
          if (widget.askReason || widget.noteLabel != null) ...[
            const SizedBox(height: ZSpace.sm),
            TextField(
              key: const Key('ops-reason'),
              controller: _reason,
              maxLength: 300,
              autofocus: true,
              decoration: InputDecoration(labelText: widget.noteLabel ?? l['mo.reason']),
              onChanged: (_) => setState(() {}),
            ),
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
