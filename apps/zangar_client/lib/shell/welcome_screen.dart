import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../ui/strings.dart';

/// V3.1 127:102731: the pre-auth welcome - photo, headline, text, continue and sign in.
/// Shown once per install (persisted in AppSettings).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.onDone, required this.onSignIn});
  final VoidCallback onDone;
  final VoidCallback onSignIn;

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(z.radiusMedia),
                child: Image.asset(
                  'assets/welcome/home.jpg',
                  key: const Key('welcome-photo'),
                  height: (box.maxHeight - 160).clamp(96.0, 400.0),
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: 16),
              Semantics(header: true, child: Text(s['welcomeTitle'], key: const Key('welcome-title'), style: ZV31Text.headline.copyWith(color: z.ink))),
              const SizedBox(height: 16),
              Text(s['welcomeBody'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
            ]),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton(key: const Key('welcome-next'), onPressed: onDone, child: Text(s['welcomeNext'])),
          const SizedBox(height: 8),
          TextButton(key: const Key('welcome-signin'), onPressed: onSignIn, child: Text(s['welcomeSignIn'])),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => AccountTheme(
        builder: (context) => Scaffold(key: const Key('welcome'), body: SafeArea(child: Builder(builder: _body))),
      );
}
