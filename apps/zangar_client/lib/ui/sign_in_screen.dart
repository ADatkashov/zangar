import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart' show PhoneFieldController, PhoneFieldStyle, ZangarPhoneField;

import '../auth/auth_controller.dart';
import '../auth/phone.dart';
import 'entry_frame.dart';
import 'sign_in_header.dart';
import 'sms_code_field.dart';
import 'strings.dart';

/// Sign-in, fully inside the app: screen 1 asks for the phone number, screen 2 for the SMS code (ADR-009). The server checks the code and
/// enforces expiry, attempt and resend limits; this screen only shows what it answered. The system browser is used only as an
/// announced fallback (native sign-in not enabled on the server, or the account needs a step the app cannot show).
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.controller, this.onLanguage, this.onBack});

  final AuthController controller;

  /// Manual RU/KK/EN override (null hides the switcher).
  final ValueChanged<String>? onLanguage;

  /// Set when sign-in is a root-level state (not a pushed route): leaves it instead of popping.
  final VoidCallback? onBack;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _phone = PhoneFieldController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  Timer? _tick;
  bool _resent = false;

  AuthController get c => widget.controller;
  ValueChanged<String>? get onLanguage => widget.onLanguage;

  @override
  void initState() {
    super.initState();
    c.addListener(_onChange);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && c.phase == SignInPhase.codeEntry) setState(() {});
    });
  }

  void _onChange() {
    // a new code screen starts with an empty field; a dead or wrong code keeps what was typed so it can be corrected
    if (c.phase != SignInPhase.codeEntry && c.phase != SignInPhase.verifying) {
      _code.clear();
    }
    if (c.phase != SignInPhase.codeEntry) _resent = false;
  }

  @override
  void dispose() {
    c.removeListener(_onChange);
    _tick?.cancel();
    _phone.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Listen to the controller so the screen also rebuilds when pushed as a route (guest guard), not only
    // when the app-level home switch recreates it on phase changes.
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final s = Strings.of(context);
    final phase = c.phase;
    final busyPhase =
        phase == SignInPhase.connecting ||
        phase == SignInPhase.inBrowser ||
        phase == SignInPhase.completing ||
        phase == SignInPhase.sendingCode ||
        phase == SignInPhase.verifying;
    final failedPhase = phase == SignInPhase.cancelled || phase == SignInPhase.failed || phase == SignInPhase.unavailable || phase == SignInPhase.sessionExpired;
    final showCode = phase == SignInPhase.codeEntry;

    VoidCallback? back;
    Key? backKey;
    if (showCode) {
      backKey = const Key('code-back');
      back = c.editPhone;
    } else if (!busyPhase && (widget.onBack != null || Navigator.of(context).canPop())) {
      backKey = const Key('phone-back');
      back = widget.onBack ?? () => Navigator.of(context).pop();
    }

    final frame = EntryFrame(
      backKey: backKey,
      backLabel: s['back'],
      onBack: back,
      trailing: !busyPhase && onLanguage != null ? SignInLanguageSwitch(current: s.sdkLocale, onChanged: onLanguage!) : null,
      children: (context) => busyPhase
          ? _busy(context, s)
          : failedPhase
              ? _failed(context, s)
              : showCode
                  ? _codeForm(context, s)
                  : _phoneForm(context, s),
      footer: busyPhase || failedPhase
          ? const []
          : showCode
              ? [_confirmButton(s)]
              : [_getCodeButton(s), _passkeyButton(s)],
    );
    // System Back / swipe: the code step returns to the phone step first; a root-level sign-in leaves via onBack.
    return PopScope(
      canPop: !showCode && widget.onBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (showCode) {
          c.editPhone();
        } else {
          widget.onBack?.call();
        }
      },
      child: frame,
    );
  }

  List<Widget> _busy(BuildContext context, Strings s) {
    final text = switch (c.phase) {
      SignInPhase.connecting => c.waking ? ColdStartMessages.of(s.sdkLocale, WarmUpPhase.waking) : s['connecting'],
      SignInPhase.inBrowser => s['inBrowser'],
      SignInPhase.sendingCode => s['sendingCode'],
      SignInPhase.verifying => s['verifying'],
      _ => s['completing'],
    };
    return [
      const SizedBox(height: 120),
      const Center(child: CircularProgressIndicator(key: Key('progress'))),
      const SizedBox(height: 24),
      Text(text, key: const Key('status'), textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: ZV31.of(context).ink)),
      const SizedBox(height: 24),
      // The wake-up wait can be cancelled. Once the browser is open the user closes it (Back); Cancel then only hides nothing,
      // so it is offered only while connecting.
      if (c.phase == SignInPhase.connecting) Center(child: OutlinedButton(key: const Key('cancel'), onPressed: c.cancel, child: Text(s['cancel']))),
    ];
  }

  /// V3.1 127:104716 without its illustration: a glyph, what happened and the way on.
  List<Widget> _failed(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final expired = c.phase == SignInPhase.sessionExpired;
    final (title, msg) = switch (c.phase) {
      SignInPhase.cancelled => (s['cancelledTitle'], s['cancelledBody']),
      SignInPhase.unavailable => (s['failedTitle'], ColdStartMessages.of(s.sdkLocale, WarmUpPhase.unavailable)),
      SignInPhase.sessionExpired => (s['expiredTitle'], s['expiredBody']),
      _ => (s['failedTitle'], s['failedBody']),
    };
    return [
      const SizedBox(height: 64),
      Center(
        child: Container(
          width: 88,
          height: 88,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
          child: ZV31Icon(expired ? ZV31Glyph.lock : ZV31Glyph.alert, size: 40, color: z.primary),
        ),
      ),
      const SizedBox(height: 16),
      Text(title, key: const Key('result-title'), style: ZV31Text.section.copyWith(color: z.ink), textAlign: TextAlign.center),
      const SizedBox(height: 12),
      Text(msg, key: const Key('result-body'), style: ZV31Text.body.copyWith(color: z.inkMuted), textAlign: TextAlign.center),
      const SizedBox(height: 24),
      FilledButton(key: const Key('retry'), onPressed: c.retry, child: Text(s['retry'])),
      if (!expired) TextButton(key: const Key('back'), onPressed: c.dismiss, child: Text(s['back'])),
    ];
  }

  String? _phoneErrorText(Strings s) => switch (c.phoneError) {
        null => null,
        NativeSignInError.invalidPhone => s['phoneInvalid'],
        NativeSignInError.rateLimited => s['phoneRateLimited'],
        NativeSignInError.deliveryFailed => s['phoneDeliveryFailed'],
        _ => s['phoneNetwork'],
      };

  String? _codeErrorText(Strings s) => switch (c.codeError) {
        null => null,
        NativeSignInError.invalidCode => s['codeInvalid'],
        NativeSignInError.expired => s['codeExpired'],
        NativeSignInError.tooManyAttempts => s['codeTooMany'],
        NativeSignInError.rateLimited => s['phoneRateLimited'],
        NativeSignInError.deliveryFailed => s['phoneDeliveryFailed'],
        _ => s['codeNetwork'],
      };

  void _submit() => c.submitPhone(_phone.e164 ?? _phone.text);

  List<Widget> _phoneForm(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    if (_phone.text.isEmpty && c.phone != null) _phone.setRaw(c.phone!);
    return [
      Semantics(header: true, child: Text(s['phoneTitle'], key: const Key('welcome-title'), style: ZV31Text.headline.copyWith(color: z.ink))),
      const SizedBox(height: 12),
      Text(s['phoneBody'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
      const SizedBox(height: 16),
      Text(s['phoneLabel'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      const SizedBox(height: 6),
      ZangarPhoneField(
        controller: _phone,
        errorText: _phoneErrorText(s),
        onChanged: () => setState(() {}),
        onSubmitted: (_) => _submit(),
        style: PhoneFieldStyle(
          fill: z.surface,
          border: z.controlBorder,
          radius: z.radiusControl,
          height: 56,
          text: ZV31Text.subtitle.copyWith(color: z.ink),
          dividerColor: z.divider,
          flagSize: const Size(29, 17),
        ),
      ),
      if (c.browserFallback) ...[
        const SizedBox(height: 8),
        Text(s['browserFallbackNote'], key: const Key('fallback-note'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
      const SizedBox(height: 8),
      ZV31ListRow(key: const Key('safe-login-note'), title: s['safeLoginTitle'], subtitle: s['safeLoginBody'], icon: ZV31Glyph.lock),
    ];
  }

  Widget _getCodeButton(Strings s) => FilledButton(key: const Key('sign-in'), onPressed: _phone.isValid ? _submit : null, child: Text(s['getCode']));

  Widget _passkeyButton(Strings s) => OutlinedButton.icon(key: const Key('passkey-sign-in'), onPressed: c.signInWithPasskey, icon: const Icon(Icons.key_rounded), label: Text(s['passkeySignIn']));

  List<Widget> _codeForm(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final dead = c.codeDead;
    final left = c.resendSeconds;
    final error = _codeErrorText(s);
    final length = c.challenge?.codeLength ?? 6;
    final mm = (left ~/ 60).toString().padLeft(2, '0');
    final ss = (left % 60).toString().padLeft(2, '0');
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    return [
      Semantics(header: true, child: Text(s['codeTitle'], key: const Key('code-title'), style: ZV31Text.headline.copyWith(color: z.ink))),
      const SizedBox(height: 12),
      Wrap(spacing: 4, children: [
        Text(s['codeSentTo'], key: const Key('code-sent-to'), style: muted),
        Text(maskPhone(c.phone ?? ''), key: const Key('code-phone-number'), style: muted),
      ]),
      const SizedBox(height: 16),
      SmsCodeField(controller: _code, focusNode: _codeFocus, length: length, label: s['codeLabel'], error: error, enabled: !dead, onSubmitted: c.submitCode),
      if (_resent && error == null) ...[
        const SizedBox(height: 8),
        Text(s['resendSent'], key: const Key('resent-note'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
      const SizedBox(height: 16),
      if (left > 0)
        Text('${s['resendIn']} $mm:$ss', key: const Key('resend-wait'), textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted))
      else
        OutlinedButton(
          key: const Key('resend'),
          onPressed: c.busy
              ? null
              : () async {
                  await c.resendCode();
                  if (mounted && c.codeError == null) setState(() => _resent = true);
                },
          child: Text(s['resend']),
        ),
      const SizedBox(height: 8),
      Center(child: TextButton(key: const Key('change-phone'), onPressed: c.editPhone, child: Text(s['changePhone']))),
    ];
  }

  /// In the light theme the fill is the older [ZV2.primary]: `scripts/dev-login-capture.py` finds this button on
  /// DEV by that exact colour, and the V3.1 primary is a few steps lighter.
  Widget _confirmButton(Strings s) => Builder(
        builder: (context) => FilledButton(
          key: const Key('confirm'),
          onPressed: c.codeDead ? null : () => c.submitCode(_code.text),
          style: Theme.of(context).brightness == Brightness.light && !c.codeDead ? FilledButton.styleFrom(backgroundColor: ZV2.primary) : null,
          child: Text(s['confirm']),
        ),
      );
}
