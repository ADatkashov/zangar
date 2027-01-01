import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../auth/auth_guard.dart';
import '../ui/action_state.dart';
import '../ui/strings.dart';

/// The "Заказы" tab of a guest (V3.1 127:104162): the orders are personal, signing in is the way on.
class GuestOrders extends StatelessWidget {
  const GuestOrders({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AccountTheme(builder: (context) {
      final z = ZV31.of(context);
      return ColoredBox(
        color: z.bg,
        child: ListView(key: const Key('guest-orders'), padding: EdgeInsets.zero, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Semantics(header: true, child: Text(s['orTitle'], key: const Key('orders-title'), style: ZV31Text.headline.copyWith(color: z.ink))),
          ),
          ActionState(glyph: ZV31Glyph.lock, title: s['orGuestTitle'], body: s['orGuestBody'], action: s['signIn'], actionKey: const Key('guest-orders-login'), primary: true, onAction: () => AuthGuard.pushSignIn(context)),
        ]),
      );
    });
  }
}
