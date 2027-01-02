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
import '../security_trust/trust_strings.dart';

/// Frames 127:246438 (block) and the unblock dialog: title, explanation, labelled reason, text "cancel" and one action.
/// The frame draws no term and no note for the client, so a block lasts until it is lifted.
class _DecisionDialog extends StatefulWidget {
  const _DecisionDialog({required this.block});
  final bool block;

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final _reason = TextEditingController();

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
    final cancel = TrustStrings.of(context)['cancel'];
    final block = widget.block;
    void submit() => Navigator.of(context).pop<String>(_reason.text.trim());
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
Future<bool> changeClientBlock(BuildContext context, ControlAccess access, String subject, {required bool block, VoidCallback? onStart}) async {
  final ClientDirectoryApi api = access.directory!;
  final a = AdminStrings.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final decision = await showDialog<String>(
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
      final RestrictionTerms terms = (reason: decision, partyNote: null, expiresAt: null);
      await api.block(subject, terms);
    } else {
      await api.unblock(subject, reason: decision);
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
