import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/admin_errors.dart';
import '../../clients/client_directory_api.dart';
import '../../restrictions/restrictions_api.dart';
import '../../shell/unsaved_guard.dart';
import '../localization/admin_strings.dart';
import '../localization/people_loc.dart';
import '../people_v31.dart';
import '../restrictions/restriction_strings.dart';
import '../security_trust/trust_dialog.dart' show CodeField;
import '../security_trust/trust_strings.dart';

typedef _Decision = ({String reason, String note, String days});

/// Frames 127:246438 (block) and the unblock dialog: title, explanation, labelled reason, text "cancel" and one action.
class _DecisionDialog extends StatefulWidget {
  const _DecisionDialog({required this.block});
  final bool block;

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final _reason = TextEditingController();
  var _note = '';
  var _days = '0';

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(text, style: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted)),
  );

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final p = PeopleStrings.of(context);
    final a = AdminStrings.of(context);
    final r = RestrictionStrings.of(context);
    final cancel = TrustStrings.of(context)['cancel'];
    final block = widget.block;
    void submit() => Navigator.of(context).pop<_Decision>((reason: _reason.text.trim(), note: _note.trim(), days: _days));
    final ready = _reason.text.trim().isNotEmpty;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusCard)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(p[block ? 'blockTitle' : 'unblockTitle'], style: ZV31Text.title.copyWith(color: z.ink)),
              const SizedBox(height: 16),
              Text(p[block ? 'blockBody' : 'unblockBody'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
              _label(context, a['cdReasonRequired']),
              TextField(
                key: Key(block ? 'trust-reason' : 'reason-field'),
                controller: _reason,
                maxLength: 500,
                minLines: 1,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(counterText: ''),
              ),
              if (block) ...[
                const SizedBox(height: 16),
                CodeField(
                  key: const Key('restrict-expiry'),
                  label: r['expiry'],
                  value: _days,
                  labels: {'0': r['noExpiry'], '1': r['day1'], '7': r['day7'], '30': r['day30'], '90': r['day90']},
                  onChanged: (v) => setState(() => _days = v),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('restrict-note'),
                  maxLength: 500,
                  minLines: 1,
                  maxLines: 3,
                  onChanged: (v) => _note = v,
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: r['partyNote'],
                    helperText: r['partyNoteHint'],
                    helperMaxLines: 3,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(120, 48))),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(cancel),
                  ),
                  FilledButton(
                    key: Key(block ? 'trust-confirm' : 'reason-confirm'),
                    style: block
                        ? dangerSoftButton(context).copyWith(minimumSize: const WidgetStatePropertyAll(Size(180, 48)))
                        : const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(200, 48))),
                    onPressed: ready ? submit : null,
                    child: Text(block ? p['blockConfirm'] : a['cdUnblock']),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks, then blocks or unblocks the client and reports the outcome. [onStart] fires once the operator confirmed.
/// Returns false when cancelled.
Future<bool> changeClientBlock(
  BuildContext context,
  ControlAccess access,
  String subject, {
  required bool block,
  VoidCallback? onStart,
}) async {
  final ClientDirectoryApi api = access.directory!;
  final a = AdminStrings.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final decision = await showDialog<_Decision>(
    context: context,
    builder: (_) => PeopleTheme(
      builder: (_) => UnsavedChangesGuard(discardResult: null, child: _DecisionDialog(block: block)),
    ),
  );
  if (decision == null) return false;
  onStart?.call();
  String message;
  try {
    if (block) {
      final RestrictionTerms terms = (
        reason: decision.reason,
        partyNote: decision.note.isEmpty ? null : decision.note,
        expiresAt: decision.days == '0' ? null : DateTime.now().add(Duration(days: int.parse(decision.days))),
      );
      await api.block(subject, terms);
    } else {
      await api.unblock(subject, reason: decision.reason);
    }
    access.clients?.setBlocked(subject, block);
    message = a[block ? 'cdDoneBlock' : 'cdDoneUnblock'];
  } on Object catch (e) {
    message = a[adminErrorKey(e)];
  }
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
  return true;
}
