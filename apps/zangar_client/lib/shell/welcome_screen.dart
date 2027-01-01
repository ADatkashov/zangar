import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../ui/sign_in_header.dart' show LanguageChip;
import '../ui/strings.dart';

/// V3.1 127:102731: the pre-auth welcome (three slides, dots, continue, sign-in shortcut, register link).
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

  Widget _slide(BuildContext context, int i) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final slide = _slides[i];
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // The frame draws a photograph here; the app has no licensed one, so the panel holds only a glyph.
            Container(
              height: (box.maxHeight - 160).clamp(96.0, 380.0),
              margin: const EdgeInsets.only(top: 12, bottom: 16),
              decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusMedia)),
              child: Icon(slide.icon, size: 72, color: z.primary),
            ),
            Semantics(header: true, child: Text(s[slide.title], key: Key('welcome-title-$i'), style: ZV31Text.headline.copyWith(color: z.ink))),
            const SizedBox(height: 12),
            Text(s[slide.body], style: ZV31Text.body.copyWith(color: z.inkMuted)),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Widget _dots(ZV31 z) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < _slides.length; i++)
            Container(
              key: Key('welcome-dot-$i'),
              width: 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(color: i == _index ? z.primary : z.controlBorder, shape: BoxShape.circle),
            ),
        ],
      );

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(children: [
      Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: InkWell(key: const Key('welcome-lang'), onTap: _cycleLanguage, borderRadius: BorderRadius.circular(24), child: LanguageChip(code: widget.langCode)),
        ),
      ),
      Expanded(
        child: PageView.builder(controller: _page, itemCount: _slides.length, onPageChanged: (i) => setState(() => _index = i), itemBuilder: _slide),
      ),
      const SizedBox(height: 8),
      _dots(z),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton(key: const Key('welcome-next'), onPressed: _next, child: Text(s['welcomeNext'])),
          TextButton(key: const Key('welcome-signin'), onPressed: widget.onDone, child: Text(s['welcomeSignIn'])),
          TextButton(
            key: const Key('welcome-register'),
            onPressed: widget.onDone,
            style: TextButton.styleFrom(foregroundColor: z.inkMuted),
            child: Text('${s['welcomeNoAccount']} ${s['welcomeRegister']}', textAlign: TextAlign.center),
          ),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => AccountTheme(
        builder: (context) => Scaffold(key: const Key('welcome'), body: SafeArea(child: Builder(builder: _body))),
      );
}
