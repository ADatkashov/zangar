import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Shown right after a real sign-out ("До новых встреч", ref 46): sign in again, or continue as a guest —
/// the app never forces the phone form on someone who just left.
class LoggedOutScreen extends StatelessWidget {
  const LoggedOutScreen({super.key, required this.onSignIn, required this.onContinueAsGuest});
  final VoidCallback onSignIn;
  final VoidCallback onContinueAsGuest;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('logged-out'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.lg),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Center(child: ZangarSparkleMark(size: 72)),
            const SizedBox(height: ZSpace.lg),
            Text(s['loggedOutTitle'], key: const Key('logged-out-title'), textAlign: TextAlign.center, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: ZSpace.sm),
            Text(s['loggedOutBody'], textAlign: TextAlign.center, style: t.bodyLarge?.copyWith(color: z.muted)),
            const SizedBox(height: ZSpace.lg),
            FilledButton(key: const Key('logged-out-signin'), onPressed: onSignIn, child: Text(s['loggedOutButton'])),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(key: const Key('logged-out-guest'), onPressed: onContinueAsGuest, child: Text(s['loggedOutGuest'])),
          ]),
        ),
      ),
    );
  }
}
