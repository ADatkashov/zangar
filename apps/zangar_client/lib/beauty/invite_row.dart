import 'package:material_ui/material_ui.dart';

import '../account/account_widgets.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'invite_screen.dart';

/// The profile entry for a specialist who got an invite code from a salon.
class InviteRow extends StatelessWidget {
  const InviteRow({super.key, required this.store});
  final BeautyStore store;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AccountCard(children: [
        AccountRow(
          key: const Key('menu-invite'),
          icon: Icons.badge_outlined,
          label: s['beInvite'],
          value: s['beInviteSub'],
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => InviteScreen(store: store))),
        ),
      ]),
    );
  }
}
