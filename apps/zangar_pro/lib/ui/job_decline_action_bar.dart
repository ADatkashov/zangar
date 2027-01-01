import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// Foot of the decline screen: the quiet red confirm (off until a reason is chosen, which the contract requires)
/// and the way back.
class DeclineActionBar extends StatelessWidget {
  const DeclineActionBar({
    super.key,
    required this.busy,
    required this.canConfirm,
    required this.onConfirm,
  });

  final bool busy;
  final bool canConfirm;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              key: const Key('decline-confirm'),
              onPressed: busy || !canConfirm ? null : onConfirm,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                backgroundColor: z.danger.withValues(alpha: 0.12),
                foregroundColor: z.danger,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(busy ? '…' : s['declineConfirmButton'], textAlign: TextAlign.center),
            ),
            const SizedBox(height: ZSpace.xs),
            TextButton(
              key: const Key('decline-back'),
              onPressed: busy ? null : () => Navigator.maybePop(context), // asks first when something was entered
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(s['declineBack']),
            ),
          ],
        ),
      ),
    );
  }
}
