import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'strings.dart';

/// The decline-reason taxonomy (B3, ref 23): the same codes the server accepts.
const declineReasons = ['no_specialists', 'overloaded', 'out_of_scope', 'out_of_area', 'other'];

/// Picks why the company declines a pending request: a reason code (required) plus an optional comment
/// the customer will see. Returns null when dismissed without choosing.
Future<DeclineChoice?> showDeclineSheet(BuildContext context) {
  return showDialog<DeclineChoice>(
    context: context,
    builder: (_) => const _DeclineDialog(),
  );
}

class _DeclineDialog extends StatefulWidget {
  const _DeclineDialog();

  @override
  State<_DeclineDialog> createState() => _DeclineDialogState();
}

class _DeclineDialogState extends State<_DeclineDialog> {
  String? _reason;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AlertDialog(
      title: Text(s['declineReasonTitle']),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final code in declineReasons)
              Semantics(
                selected: _reason == code,
                label: s['declineReason_$code'],
                child: InkWell(
                  key: Key('decline-reason-$code'),
                  onTap: () => setState(() => _reason = code),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
                    child: Row(
                      children: [
                        Icon(
                          _reason == code ? Icons.check_circle : Icons.radio_button_unchecked,
                          color: _reason == code ? Theme.of(context).colorScheme.primary : null,
                        ),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: Text(s['declineReason_$code'])),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: ZSpace.sm),
            TextField(
              key: const Key('decline-comment'),
              controller: _comment,
              maxLength: 240,
              decoration: InputDecoration(hintText: s['declineCommentHint']),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s['back']),
        ),
        FilledButton(
          key: const Key('decline-confirm'),
          onPressed: _reason == null
              ? null
              : () {
                  final comment = _comment.text.trim();
                  Navigator.pop(context, (reason: _reason!, comment: comment.isEmpty ? null : comment));
                },
          child: Text(s['declineConfirm']),
        ),
      ],
    );
  }
}
