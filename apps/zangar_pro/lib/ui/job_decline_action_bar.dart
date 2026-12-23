import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// Bottom bar of the decline screen (ref 23): the red confirm button (muted until a reason is chosen, because the reason is required by
/// the backend contract) and the outlined cancel button.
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
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              key: const Key('decline-confirm'),
              onPressed: busy || !canConfirm ? null : onConfirm,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: z.danger,
                foregroundColor: Colors.white,
                disabledBackgroundColor: z.danger.withValues(alpha: 0.4),
                disabledForegroundColor: Colors.white.withValues(alpha: 0.9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: t.labelLarge?.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(busy ? '…' : s['declineConfirmButton']),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(
              key: const Key('decline-back'),
              onPressed: busy ? null : () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: z.card,
                foregroundColor: z.ink,
                side: BorderSide(color: z.outline.withValues(alpha: 0.8)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(s['cancelAction']),
            ),
          ],
        ),
      ),
    );
  }
}
