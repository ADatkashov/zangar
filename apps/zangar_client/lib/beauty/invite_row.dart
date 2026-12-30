import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_ui.dart';
import 'invite_screen.dart';

/// The profile entry for a specialist who got an invite code from a salon.
class InviteRow extends StatelessWidget {
  const InviteRow({super.key, required this.store});
  final BeautyStore store;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: u(18)),
      child: BeautyCard(
        key: const Key('menu-invite'),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => InviteScreen(store: store))),
        child: Row(children: [
          Icon(Icons.badge_outlined, color: c.icon, size: u(52)),
          SizedBox(width: u(20)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['beInvite'], style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink)),
              Text(s['beInviteSub'], style: zHomeText(size: u(25), color: c.hint, height: 1.3)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: c.hint),
        ]),
      ),
    );
  }
}
