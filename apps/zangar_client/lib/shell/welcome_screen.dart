import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Ref 25: the pre-auth welcome carousel (three slides, dots, continue, sign-in shortcut, register link).
/// Presentation only: sign-in itself is unchanged (phone OTP creates the account server-side, so the
/// register link lands on the same sign-in screen). Shown once per install (persisted in AppSettings).
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onDone, required this.langCode, required this.onLanguage});
  final VoidCallback onDone;
  final String langCode;
  final ValueChanged<String> onLanguage;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _page = PageController();
  int _index = 0;

  static const _slides = [
    (icon: Icons.home_repair_service_rounded, title: 'welcome1Title', body: 'welcome1Body'),
    (icon: Icons.event_available_rounded, title: 'welcome2Title', body: 'welcome2Body'),
    (icon: Icons.verified_user_rounded, title: 'welcome3Title', body: 'welcome3Body'),
  ];

  void _next() {
    if (_index < _slides.length - 1) {
      _page.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    } else {
      widget.onDone();
    }
  }

  void _cycleLanguage() {
    const order = ['ru', 'kk', 'en'];
    final next = order[(order.indexOf(widget.langCode) + 1) % order.length];
    widget.onLanguage(next);
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('welcome'),
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.all(ZSpace.md),
              child: ActionChip(
                key: const Key('welcome-lang'),
                avatar: const Icon(Icons.language_rounded, size: 18),
                label: Text(widget.langCode.toUpperCase()),
                onPressed: _cycleLanguage,
              ),
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _page,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final slide = _slides[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.lg),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const ZangarSparkleMark(size: 72),
                    const SizedBox(height: ZSpace.md),
                    Text('ZANGAR', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 2), textScaler: TextScaler.noScaling),
                    const SizedBox(height: ZSpace.lg),
                    Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: z.primaryContainer),
                      child: Icon(slide.icon, size: 72, color: z.primary),
                    ),
                    const SizedBox(height: ZSpace.lg),
                    Text(s[slide.title], key: Key('welcome-title-$i'), textAlign: TextAlign.center, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: ZSpace.sm),
                    Text(s[slide.body], textAlign: TextAlign.center, style: t.bodyLarge?.copyWith(color: z.muted)),
                  ]),
                );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _slides.length; i++)
                Container(
                  key: Key('welcome-dot-$i'),
                  width: i == _index ? 24 : 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: i == _index ? z.primary : z.skeleton, borderRadius: BorderRadius.circular(4)),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.lg, ZSpace.md, ZSpace.lg, ZSpace.sm),
            child: FilledButton(key: const Key('welcome-next'), onPressed: _next, child: Text(s['welcomeNext'])),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.lg),
            child: OutlinedButton(key: const Key('welcome-signin'), onPressed: widget.onDone, child: Text(s['welcomeSignIn'])),
          ),
          TextButton(
            key: const Key('welcome-register'),
            onPressed: widget.onDone,
            child: Text.rich(TextSpan(text: '${s['welcomeNoAccount']} ', children: [TextSpan(text: s['welcomeRegister'], style: TextStyle(color: z.primary, fontWeight: FontWeight.w700))])),
          ),
          const SizedBox(height: ZSpace.sm),
        ]),
      ),
    );
  }
}

/// Ref 46: shown right after sign-out ("До новых встреч") with a way back to sign-in.
class LoggedOutScreen extends StatelessWidget {
  const LoggedOutScreen({super.key, required this.onSignIn});
  final VoidCallback onSignIn;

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
          ]),
        ),
      ),
    );
  }
}
