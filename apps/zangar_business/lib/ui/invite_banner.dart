import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';
import 'strings.dart';

/// Ref 68: the intro card on top of the dedicated invite screen.
class InviteIntroBanner extends StatelessWidget {
  const InviteIntroBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      key: const Key('invite-intro'),
      decoration: BoxDecoration(
        color: dark ? BizColors.brandPanelDark : BizColors.brandSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ZSpace.md),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: dark ? BizColors.brandSurfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const SizedBox(
                width: 64,
                height: 64,
                child: Icon(Icons.person_add_alt_1_outlined, color: BizColors.brand, size: 32),
              ),
            ),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s['inviteIntroTitle'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(s['inviteIntroBody'], style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ref 68: the SMS notice above the submit button.
class InviteSmsNote extends StatelessWidget {
  const InviteSmsNote({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      key: const Key('invite-sms-note'),
      decoration: BoxDecoration(
        color: dark ? BizColors.brandPanelDark : BizColors.brandSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ZSpace.md),
        child: Row(
          children: [
            const Icon(Icons.info_outline, color: BizColors.brand),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(Strings.of(context)['inviteSmsNote'], style: theme.textTheme.bodyMedium)),
          ],
        ),
      ),
    );
  }
}
