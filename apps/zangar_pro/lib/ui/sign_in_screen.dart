import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../auth/pro_auth.dart';
import '../shell/app_settings.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// Sign-in page. The phone and SMS-code screens live in the app (ADR-009); the system browser is only the fallback, and for a
/// production Control (password + TOTP, no SMS) the only path.
const _deepGreen = Color(0xFF0B5A3C);

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.auth,
    this.requestPhoneCode,
    this.verifyPhoneCode,
    this.settings,
  });
  final ProAuth auth;

  /// Language choice (Ref 2 shows RU / KK / EN along the bottom edge); null hides the row (tests).
  final AppSettings? settings;

  /// Test seams for the design captures (the real session methods by default):
  /// the OTP screen needs a server challenge, which a headless test cannot ask
  /// the real Identity session for. Production passes null.
  final RequestPhoneCode? requestPhoneCode;
  final VerifyPhoneCode? verifyPhoneCode;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final PhoneSignInController _phone = PhoneSignInController(
    requestCode:
        widget.requestPhoneCode ?? widget.auth.session.requestPhoneCode,
    verifyCode: widget.verifyPhoneCode ?? widget.auth.session.verifyPhoneCode,
    onSignedIn: widget.auth.completeNative,
    onBrowserFallback: widget.auth.signIn,
  );

  /// In-app phone sign-in is on for this build.
  bool get _nativePhone => true;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final busy = auth.phase == ProAuthPhase.signingIn;
    final note = switch (auth.phase) {
      ProAuthPhase.cancelled => s['signInCancelled'],
      ProAuthPhase.failed => s['signInFailed'],
      ProAuthPhase.sessionExpired => s['sessionExpired'],
      ProAuthPhase.signingIn => s['signingIn'],
      _ => null,
    };
    final lang = Localizations.localeOf(context).languageCode;
    final phoneScaffold = Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 84),
                      // Ref 2: centered brand block, then the left-aligned title and hint.
                      Align(
                        alignment: Alignment.center,
                        child: Column(
                          children: [
                            const ProZMark(width: 76),
                            const SizedBox(height: 6),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'ZANGAR ',
                                    style: TextStyle(color: _ink(z)),
                                  ),
                                  TextSpan(
                                    text: 'Pro',
                                    style: TextStyle(
                                      color: _ink(z),
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                              textScaler: TextScaler.noScaling,
                              style: const TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 36,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                                height: 1.0,
                              ),
                            ),
                            Text(
                              'HOME SERVICES',
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.2,
                                letterSpacing: 6,
                                color: _ink(z),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 44),
                      Text(
                        s['signInTitle'],
                        key: const Key('sign-in-title'),
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 41,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: ZSpace.sm),
                      Text(
                        s['signInBody'],
                        style: t.bodyLarge?.copyWith(
                          color: z.muted,
                          fontSize: 19,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_nativePhone && !busy)
                        PhoneSignInView(
                          controller: _phone,
                          showLabel: false,
                          submitGap: 34,
                          continueLabelKey: 'continue',
                          fieldStyle: PhoneFieldStyle(
                            fill: z.card,
                            border: z.outline,
                            focusBorder: ProPalette.emerald,
                            radius: 16,
                            height: 64,
                            text: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w500,
                              color: z.ink,
                            ),
                            hintText: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w400,
                              color: z.muted.withValues(alpha: .7),
                            ),
                            flagSize: const Size(32, 22),
                          ),
                          submitStyle: FilledButton.styleFrom(
                            backgroundColor: ProPalette.emerald,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: ProPalette.emerald
                                .withValues(alpha: .38),
                            disabledForegroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(62),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        )
                      else
                        FilledButton(
                          key: const Key('sign-in'),
                          onPressed: busy ? null : auth.signIn,
                          child: Text(s['signIn']),
                        ),
                      if (note != null) ...[
                        const SizedBox(height: ZSpace.md),
                        Text(
                          note,
                          key: const Key('sign-in-note'),
                          style: t.bodyMedium?.copyWith(
                            color: auth.phase == ProAuthPhase.failed
                                ? z.danger
                                : z.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (widget.settings != null)
              Padding(
                padding: const EdgeInsets.only(top: ZSpace.md, bottom: 44),
                child: _LanguageRow(
                  current: lang,
                  onSelected: widget.settings!.setLanguage,
                ),
              ),
          ],
        ),
      ),
    );
    return ListenableBuilder(
      listenable: _phone,
      builder: (context, _) {
        final inCode =
            _nativePhone &&
            (_phone.phase == PhoneSignInPhase.codeEntry ||
                _phone.phase == PhoneSignInPhase.verifying);
        return inCode ? _otpPage(context) : phoneScaffold;
      },
    );
  }

  /// Ref 3: back header with the small brand lockup, title, hint, code cells, confirm, resend, number pill.
  Widget _otpPage(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final n = _phone.challenge?.codeLength ?? 6;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // The code page is a state of this screen, not a route: system back / swipe returns to the phone form
    // (never exits the app from here); while the code is being checked back is ignored.
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _phone.phase == PhoneSignInPhase.codeEntry) {
          _phone.editPhone();
        }
      },
      child: Scaffold(
        key: const Key('otp-page'),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 34),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Material(
                        color: z.ink.withValues(alpha: .06),
                        shape: const CircleBorder(),
                        child: IconButton(
                          key: const Key('otp-back'),
                          tooltip: MaterialLocalizations.of(context)
                              .backButtonTooltip,
                          icon: Icon(Icons.arrow_back, color: z.ink),
                          onPressed: _phone.editPhone,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 56),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _OtpLockup(ink: dark ? z.ink : _deepGreen),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),
                Text(
                  s['otpTitle'],
                  key: const Key('otp-title'),
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  s['otpBody'].replaceAll('{n}', '$n'),
                  style: TextStyle(color: z.muted, fontSize: 20, height: 1.42),
                ),
                const SizedBox(height: 32),
                PhoneSignInView(
                  controller: _phone,
                  submitGap: 36,
                  codeStyle: PhoneCodeStyle(
                    showSentLine: false,
                    cellHeight: 72,
                    cellMaxWidth: 64,
                    cellRadius: 16,
                    confirmLabelKey: 'verify',
                    stackedResend: true,
                    phonePill: true,
                    activeBorder: ProPalette.emerald,
                    cellText: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: z.ink,
                    ),
                    confirmStyle: FilledButton.styleFrom(
                      backgroundColor: ProPalette.emerald,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(64),
                      textStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: ZSpace.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _ink(ZangarColors z) =>
      Theme.of(context).brightness == Brightness.dark ? z.ink : _deepGreen;
}

/// «Русский • Қазақша • English»: the chosen language sits in a soft mint pill.
class _LanguageRow extends StatelessWidget {
  const _LanguageRow({required this.current, required this.onSelected});
  final String current;
  final ValueChanged<String> onSelected;

  static const _names = {'ru': 'Русский', 'kk': 'Қазақша', 'en': 'English'};

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final children = <Widget>[];
    for (final code in AppSettings.languages) {
      if (children.isNotEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('•', style: TextStyle(color: z.muted)),
          ),
        );
      }
      final on = code == current;
      children.add(
        InkWell(
          key: Key('language-$code'),
          borderRadius: BorderRadius.circular(999),
          onTap: () => onSelected(code),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: on ? ProPalette.emerald.withValues(alpha: .12) : null,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              _names[code]!,
              style: TextStyle(
                fontSize: 16,
                fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                color: on ? ProPalette.emerald : z.ink,
              ),
            ),
          ),
        ),
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }
}

/// The Pro mark of the sign-in reference: an orange roof chevron over a green Z.
class ProZMark extends StatelessWidget {
  const ProZMark({super.key, this.width = 76});
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * 1.05),
      painter: _ZMarkPainter(
        Theme.of(context).brightness == Brightness.dark ? ProPalette.emeraldBright : _deepGreen,
      ),
    ),
  );
}

class _ZMarkPainter extends CustomPainter {
  const _ZMarkPainter(this.zColor);
  final Color zColor;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 105);
    final roof = Path()
      ..moveTo(0, 30)
      ..lineTo(50, 0)
      ..lineTo(100, 30)
      ..lineTo(100, 44)
      ..lineTo(50, 18)
      ..lineTo(0, 44)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFFF08A14));
    final z = Path()
      ..moveTo(8, 47)
      ..lineTo(92, 47)
      ..lineTo(92, 61)
      ..lineTo(44, 88)
      ..lineTo(92, 88)
      ..lineTo(92, 72)
      ..lineTo(100, 72)
      ..lineTo(100, 105)
      ..lineTo(0, 105)
      ..lineTo(0, 92)
      ..lineTo(56, 61)
      ..lineTo(8, 61)
      ..close();
    canvas.drawPath(z, Paint()..color = zColor);
  }

  @override
  bool shouldRepaint(_ZMarkPainter old) => old.zColor != zColor;
}

/// Small brand lockup of the SMS-code reference: house-and-wrench mark, "ZANGAR" + "Pro" pill, "Home Services".
class _OtpLockup extends StatelessWidget {
  const _OtpLockup({required this.ink});
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ZANGAR Pro',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 50,
            height: 50,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.home_outlined,
                  size: 54,
                  color: ProPalette.emerald,
                  weight: 700,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Icon(Icons.build, size: 20, color: ProPalette.emerald),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ZANGAR',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: ink,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: ProPalette.emerald,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Pro',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                'Home Services',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 16,
                  color: ink.withValues(alpha: .6),
                  height: 1.1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
