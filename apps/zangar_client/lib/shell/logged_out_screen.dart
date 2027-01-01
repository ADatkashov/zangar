import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/entry_frame.dart';
import '../ui/strings.dart';

/// V3.1 127:102825, shown right after a real sign-out: sign in again, register (the same phone-OTP flow creates
/// the account server-side), or return to the guest shell. The app never forces the phone form on someone who
/// just left.
class LoggedOutScreen extends StatelessWidget {
  const LoggedOutScreen({super.key, required this.onSignIn, required this.onContinueAsGuest});

  final VoidCallback onSignIn;
  final VoidCallback onContinueAsGuest;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return EntryFrame(
      key: const Key('logged-out'),
      children: (context) {
        final z = ZV31.of(context);
        return [
          SizedBox(height: MediaQuery.sizeOf(context).height * 0.18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const ZangarGemMark(size: 32),
            const SizedBox(width: 6),
            Text('ZANGAR', textScaler: TextScaler.noScaling, style: ZV31Text.section.copyWith(color: z.ink)),
          ]),
          const SizedBox(height: 12),
          Semantics(header: true, child: Text(s['loggedOutTitle'], key: const Key('logged-out-title'), textAlign: TextAlign.center, style: ZV31Text.headline.copyWith(color: z.ink))),
          const SizedBox(height: 8),
          Text(s['loggedOutBody'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
        ];
      },
      footer: [
        FilledButton(key: const Key('logged-out-signin'), onPressed: onSignIn, child: Text(s['loggedOutButton'])),
        OutlinedButton(key: const Key('logged-out-register'), onPressed: onSignIn, child: Text(s['loggedOutRegister'])),
        TextButton(key: const Key('logged-out-guest'), onPressed: onContinueAsGuest, child: Text(s['loggedOutHome'])),
      ],
    );
  }
}
