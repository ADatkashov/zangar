import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../auth/pro_auth.dart';
import '../config.dart';
import '../shell/app_settings.dart';
import 'strings.dart';

/// Sign-in page (V3.1 frames 127:203725–203765). The phone and SMS-code screens live in the app (ADR-009); the system
/// browser is only the fallback, and for a production Control (password + TOTP, no SMS) the only path.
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
    requestCode: widget.requestPhoneCode ?? _warmThenRequest,
    verifyCode: widget.verifyPhoneCode ?? widget.auth.session.verifyPhoneCode,
    onSignedIn: widget.auth.completeNative,
    onBrowserFallback: widget.auth.signIn,
  );

  IdentityWarmUp? _warmUp;

  /// The first request of a session can hit a sleeping Identity and run into the 25 s request timeout (DEV capture: TimeoutException,
  /// shown as "no connection"), so wake it with the bounded discovery probe first, as the Client app does. A failed probe never blocks the
  /// request itself: the server answer, not the probe, decides the outcome.
  Future<NativePhoneChallenge> _warmThenRequest(String phone) async {
    final probe = AppConfig.warmUpProbe();
    if (probe != null) {
      try {
        await (_warmUp ??= IdentityWarmUp(probe: probe)).ensureAwake();
      } on IdentityUnavailableException {
        // Fall through: the request below reports the real failure.
      }
    }
    return widget.auth.session.requestPhoneCode(phone);
  }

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
    // The language row sits at the foot of the screen and scrolls with the form once large text needs the room.
    final phoneScaffold = Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, ZSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Align(alignment: AlignmentDirectional.centerStart, child: _Wordmark()),
                      const SizedBox(height: 40),
                      _Heading(s['signInTitle'], textKey: const Key('sign-in-title')),
                      const SizedBox(height: ZSpace.sm),
                      Text(s['signInBody'], style: ZV31Text.body.copyWith(color: z.muted)),
                      const SizedBox(height: 24),
                      if (_nativePhone && !busy)
                        PhoneSignInView(
                          controller: _phone,
                          submitGap: 24,
                          fieldStyle: PhoneFieldStyle(
                            fill: z.card,
                            border: z.outline,
                            focusBorder: z.primary,
                            radius: 12,
                            height: 56,
                          ),
                        )
                      else
                        FilledButton(
                          key: const Key('sign-in'),
                          onPressed: busy ? null : auth.signIn,
                          child: Text(s['signIn']),
                        ),
                      if (!busy)
                        TextButton.icon(
                          key: const Key('passkey-sign-in'),
                          onPressed: auth.signInWithPasskey,
                          icon: const Icon(Icons.key_outlined),
                          label: Text(passkeyText(context, 'signIn')),
                        ),
                      if (note != null) ...[
                        const SizedBox(height: ZSpace.md),
                        Text(
                          note,
                          key: const Key('sign-in-note'),
                          style: ZV31Text.captionStrong.copyWith(color: auth.phase == ProAuthPhase.failed ? z.danger : z.muted),
                        ),
                      ],
                      const Spacer(),
                      if (widget.settings != null)
                        Padding(
                          padding: const EdgeInsets.only(top: ZSpace.md),
                          child: _LanguageRow(current: lang, onSelected: widget.settings!.setLanguage),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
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

  /// Frames 127:203734–203765: back arrow, title, hint, the server's number of code cells, confirm, resend.
  Widget _otpPage(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final n = _phone.challenge?.codeLength ?? 6;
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
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.translate(
                  offset: const Offset(-12, 0),
                  child: IconButton(
                    key: const Key('otp-back'),
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    icon: Icon(Icons.arrow_back, color: z.ink),
                    onPressed: _phone.editPhone,
                  ),
                ),
                const SizedBox(height: ZSpace.md),
                _Heading(s['otpTitle'], textKey: const Key('otp-title')),
                const SizedBox(height: ZSpace.sm),
                Text(s['otpBody'].replaceAll('{n}', '$n'), style: ZV31Text.body.copyWith(color: z.muted)),
                const SizedBox(height: 24),
                PhoneSignInView(
                  controller: _phone,
                  submitGap: 24,
                  codeStyle: PhoneCodeStyle(
                    showSentLine: false,
                    cellHeight: 60,
                    cellMaxWidth: 52,
                    cellRadius: 12,
                    confirmLabelKey: 'verify',
                    activeBorder: z.primary,
                    cellText: ZV31Text.title.copyWith(color: z.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The screen's headline. It is large already, so it grows less than the text under it.
class _Heading extends StatelessWidget {
  const _Heading(this.text, {required this.textKey});

  final String text;
  final Key textKey;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Text(text, key: textKey, style: ZV31Text.headline.copyWith(color: ZangarColors.of(context).ink)),
    ),
  );
}

/// «ZANGAR PRO» as on the home header; the product has no new logo yet.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Semantics(
      label: 'ZANGAR PRO',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'ZANGAR',
              textScaler: TextScaler.noScaling,
              style: TextStyle(color: z.ink, fontWeight: FontWeight.w800, fontSize: 20),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(999)),
              child: Text(
                'PRO',
                textScaler: TextScaler.noScaling,
                style: TextStyle(color: Theme.of(context).colorScheme.onPrimary, fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «Русский • Қазақша • English»: the chosen language sits in a soft violet pill.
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
              color: on ? z.primaryContainer : null,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              _names[code]!,
              style: TextStyle(
                fontSize: 16,
                fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                color: on ? z.primary : z.ink,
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
