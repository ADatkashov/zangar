import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../auth/control_auth.dart';
import '../config.dart';
import 'strings.dart';
import 'control_palette.dart';

/// Sign-in page. The phone and SMS-code screens live in the app (ADR-009); the system browser is only the fallback, and for a
/// production Control (password + TOTP, no SMS) the only path.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.auth, this.onLanguage, this.nativePhoneOverride});

  /// Test seam for the design captures: forces the in-app phone form on or off. Production passes null.
  final bool? nativePhoneOverride;
  final ValueChanged<String>? onLanguage;
  final ControlAuth auth;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final PhoneSignInController _phone = PhoneSignInController(
    requestCode: widget.auth.session.requestPhoneCode,
    verifyCode: widget.auth.session.verifyPhoneCode,
    onSignedIn: widget.auth.completeNative,
    onBrowserFallback: widget.auth.signIn,
  );

  /// In-app phone sign-in is on for this build.
  bool get _nativePhone =>
      widget.nativePhoneOverride ?? (!widget.auth.isWeb && AppConfig.environmentLabel.toUpperCase() == 'DEV');

  @override
  void dispose() {
    if (_nativePhone) _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final busy = auth.phase == ControlAuthPhase.signingIn;
    final note = switch (auth.phase) {
      ControlAuthPhase.cancelled => s['signInCancelled'],
      ControlAuthPhase.failed => s['signInFailed'],
      ControlAuthPhase.sessionExpired => s['sessionExpired'],
      ControlAuthPhase.signingIn => s['signingIn'],
      _ => null,
    };
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? z.primary : controlSignInViolet;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark ? [z.card, const Color(0xff221739)] : const [Color(0xfffaf8ff), Color(0xffece7ff)],
          ),
        ),
        child: CustomPaint(
          painter: _Waves(accent),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 780;
                final inset = wide ? 64.0 : 16.0;
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: inset, vertical: ZSpace.md),
                          child: Row(
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    CustomPaint(painter: ZangarMarkPainter(accent), size: Size.square(wide ? 48 : 32)),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text.rich(
                                        TextSpan(
                                          text: 'ZANGAR ',
                                          style: t.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                                          children: [
                                            TextSpan(
                                              text: 'Control',
                                              style: TextStyle(color: accent, fontWeight: FontWeight.w500),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (wide) ...[
                                      const SizedBox(width: 24),
                                      Container(width: 1, height: 36, color: z.outline),
                                      const SizedBox(width: 24),
                                      const Icon(Icons.home_outlined, size: 28),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Home Services',
                                              style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                                            ),
                                            Text(s['controlTagline'], style: t.bodySmall?.copyWith(color: z.muted)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (widget.onLanguage != null)
                                PopupMenuButton<String>(
                                  key: const Key('sign-in-language'),
                                  initialValue: Localizations.localeOf(context).languageCode,
                                  onSelected: widget.onLanguage,
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'ru', child: Text('Русский')),
                                    PopupMenuItem(value: 'kk', child: Text('Қазақша')),
                                    PopupMenuItem(value: 'en', child: Text('English')),
                                  ],
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.language, size: 20),
                                        const SizedBox(width: 6),
                                        Text(Localizations.localeOf(context).languageCode.toUpperCase()),
                                        const Icon(Icons.expand_more, size: 18),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(minHeight: (box.maxHeight - 100).clamp(0, double.infinity)),
                          child: Align(
                            alignment: wide ? const Alignment(0, -.6) : Alignment.center,
                            child: Padding(
                              padding: const EdgeInsets.all(ZSpace.md),
                              child: Container(
                                constraints: const BoxConstraints(maxWidth: 720),
                                padding: EdgeInsets.symmetric(horizontal: wide ? 76 : 16, vertical: wide ? 54 : 20),
                                decoration: BoxDecoration(
                                  color: dark ? z.card : const Color(0xfffcfbff),
                                  border: Border.all(color: z.outline),
                                  borderRadius: BorderRadius.circular(wide ? 30 : 20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withValues(alpha: .08),
                                      blurRadius: 48,
                                      offset: const Offset(0, 16),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    if (wide)
                                      const _LoginIllustration()
                                    else
                                      Icon(Icons.admin_panel_settings_outlined, size: 48, color: accent),
                                    const SizedBox(height: ZSpace.md),
                                    Text(
                                      s['signInTitle'],
                                      key: const Key('sign-in-title'),
                                      textAlign: TextAlign.center,
                                      style: (wide ? t.displaySmall : t.titleLarge)?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: ZSpace.sm),
                                    Text(
                                      // One sentence per line like the reference; narrow screens wrap naturally.
                                      wide ? s['controlIntro'].replaceFirst('. ', '.\n') : s['controlIntro'],
                                      textAlign: TextAlign.center,
                                      style: (wide ? t.titleMedium : t.bodyLarge)?.copyWith(
                                        color: z.muted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    SizedBox(height: wide ? 42 : ZSpace.lg),
                                    if (_nativePhone && !busy)
                                      PhoneSignInView(
                                        controller: _phone,
                                        showLabel: false,
                                        fieldStyle: PhoneFieldStyle(
                                          fill: dark ? z.card : Colors.white,
                                          border: dark ? z.outline : const Color(0xffd9d3ee),
                                          radius: 14,
                                          height: 58,
                                          text: t.titleMedium,
                                        ),
                                        submitStyle: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 58),
                                          backgroundColor: controlSignInViolet,
                                          foregroundColor: Colors.white,
                                          disabledBackgroundColor: controlSignInViolet.withValues(alpha: .35),
                                          disabledForegroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                        ),
                                      )
                                    else ...[
                                      Text(
                                        s['signInBody'],
                                        textAlign: TextAlign.center,
                                        style: t.bodyMedium?.copyWith(color: z.muted),
                                      ),
                                      const SizedBox(height: ZSpace.md),
                                      FilledButton.icon(
                                        key: const Key('sign-in'),
                                        onPressed: busy ? null : auth.signIn,
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 56),
                                          backgroundColor: controlSignInViolet,
                                          foregroundColor: Colors.white,
                                        ),
                                        icon: const Icon(Icons.login),
                                        label: Text(s['signIn']),
                                      ),
                                    ],
                                    if (note != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: ZSpace.md),
                                        child: Text(
                                          note,
                                          key: const Key('sign-in-note'),
                                          textAlign: TextAlign.center,
                                          style: t.bodyMedium?.copyWith(
                                            color: auth.phase == ControlAuthPhase.failed ? z.danger : z.muted,
                                          ),
                                        ),
                                      ),
                                    const Divider(height: 40),
                                    Wrap(
                                      alignment: WrapAlignment.center,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      spacing: 8,
                                      children: [
                                        Icon(Icons.shield_outlined, color: z.muted, size: 20),
                                        Text(s['secureLogin'], style: t.bodyMedium?.copyWith(color: z.muted)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginIllustration extends StatelessWidget {
  const _LoginIllustration();
  @override
  Widget build(BuildContext context) {
    const violet = Color(0xff8950f3);
    return ExcludeSemantics(
      child: SizedBox(
        height: 260,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 484,
              height: 210,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                gradient: const LinearGradient(colors: [Color(0x12b68aff), Color(0x38cdb6ff)]),
              ),
            ),
            Transform.rotate(angle: -.09, child: const Icon(Icons.laptop_mac_outlined, size: 251, color: violet)),
            const Positioned(top: 55, child: Icon(Icons.shield, size: 98, color: violet)),
            const Positioned(top: 80, child: Icon(Icons.lock_outline, size: 40, color: Colors.white)),
            for (final (x, y, icon) in [(-.56, .38, Icons.home_outlined), (.58, -.35, Icons.equalizer)])
              Align(
                alignment: Alignment(x, y),
                child: Transform.rotate(
                  angle: -.12,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xfff5eeff),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [BoxShadow(color: Color(0x33865ce5), blurRadius: 16, offset: Offset(2, 8))],
                    ),
                    child: Icon(icon, color: violet, size: 46),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Waves extends CustomPainter {
  const _Waves(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    for (final offset in [0.0, .24]) {
      final path = Path()
        ..moveTo(0, h * (.86 + offset))
        ..cubicTo(w * .31, h * (.36 + offset), w * .52, h * (1 + offset), w * .77, h * (.59 + offset))
        ..quadraticBezierTo(w * .88, h * (.38 + offset), w, h * (.31 + offset))
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: .045));
    }
  }

  @override
  bool shouldRepaint(_Waves old) => old.color != color;
}
