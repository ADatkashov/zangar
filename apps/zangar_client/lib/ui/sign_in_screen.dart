import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import '../auth/auth_controller.dart';
import '../auth/phone.dart';
import 'strings.dart';
import 'theme.dart';

/// Sign-in, fully inside the app: screen 1 asks for the phone number, screen 2 for the SMS code (ADR-009). The server checks the code and
/// enforces expiry, attempt and resend limits; this screen only shows what it answered. The system browser is used only as an
/// announced fallback (native sign-in not enabled on the server, or the account needs a step the app cannot show).
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.controller, this.onLanguage});

  final AuthController controller;

  /// Manual RU/KK/EN override (null hides the switcher).
  final ValueChanged<String>? onLanguage;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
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
    if (c.phase != SignInPhase.codeEntry && c.phase != SignInPhase.verifying) _code.clear();
    if (c.phase != SignInPhase.codeEntry) _resent = false;
  }

  @override
  void dispose() {
    c.removeListener(_onChange);
    _tick?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final phase = c.phase;
    final busyPhase = phase == SignInPhase.connecting ||
        phase == SignInPhase.inBrowser ||
        phase == SignInPhase.completing ||
        phase == SignInPhase.sendingCode ||
        phase == SignInPhase.verifying;

    Widget body;
    if (busyPhase) {
      final text = switch (phase) {
        SignInPhase.connecting =>
          c.waking ? ColdStartMessages.of(s.sdkLocale, WarmUpPhase.waking) : s['connecting'],
        SignInPhase.inBrowser => s['inBrowser'],
        SignInPhase.sendingCode => s['sendingCode'],
        SignInPhase.verifying => s['verifying'],
        _ => s['completing'],
      };
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        const CircularProgressIndicator(key: Key('progress')),
        const SizedBox(height: 24),
        Text(text, key: const Key('status'), textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 24),
        // The wake-up wait can be cancelled. Once the browser is open the user closes it (Back); Cancel then only hides nothing,
        // so it is offered only while connecting.
        if (phase == SignInPhase.connecting)
          OutlinedButton(key: const Key('cancel'), onPressed: c.cancel, child: Text(s['cancel'])),
      ]);
    } else if (phase == SignInPhase.cancelled || phase == SignInPhase.failed || phase == SignInPhase.unavailable || phase == SignInPhase.sessionExpired) {
      final (title, msg) = switch (phase) {
        SignInPhase.cancelled => (s['cancelledTitle'], s['cancelledBody']),
        SignInPhase.unavailable => (s['failedTitle'], ColdStartMessages.of(s.sdkLocale, WarmUpPhase.unavailable)),
        SignInPhase.sessionExpired => (s['expiredTitle'], s['expiredBody']),
        _ => (s['failedTitle'], s['failedBody']),
      };
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title, key: const Key('result-title'), style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(msg, key: const Key('result-body'), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        FilledButton(key: const Key('retry'), onPressed: c.retry, child: Text(s['retry'])),
        if (phase != SignInPhase.sessionExpired) TextButton(key: const Key('back'), onPressed: c.dismiss, child: Text(s['back'])),
      ]);
    } else if (phase == SignInPhase.codeEntry) {
      body = _codeForm(s, theme);
    } else {
      body = _phoneForm(s, theme);
    }

    final showHeader = !busyPhase;
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: ZSpace.xs,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.home_repair_service, color: ZangarColors.of(context).primary),
                  const SizedBox(width: ZSpace.sm),
                  Text('ZANGAR', style: theme.textTheme.titleLarge, textScaler: TextScaler.noScaling),
                ]),
                if (showHeader && onLanguage != null) _LanguageSwitch(current: s.sdkLocale, onChanged: onLanguage!),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(ZSpace.lg),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height * 0.6),
                child: Center(child: body),
              ),
            ),
          ),
        ]),
      ),
    );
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

  Widget _phoneForm(Strings s, ThemeData theme) {
    final error = _phoneErrorText(s);
    if (_phone.text.isEmpty && c.phone != null) _phone.text = c.phone!;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s['phoneTitle'], key: const Key('welcome-title'), style: theme.textTheme.headlineMedium),
      const SizedBox(height: ZSpace.sm),
      Text(s['phoneBody'], style: theme.textTheme.bodyLarge?.copyWith(color: ZangarColors.of(context).muted)),
      const SizedBox(height: ZSpace.lg),
      TextField(
        key: const Key('phone-field'),
        controller: _phone,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.telephoneNumber],
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()\-]'))],
        decoration: InputDecoration(labelText: s['phoneLabel'], hintText: s['phoneHint'], errorText: error),
        onSubmitted: (v) => c.submitPhone(v),
      ),
      if (c.browserFallback) ...[
        const SizedBox(height: ZSpace.sm),
        Text(s['browserFallbackNote'], key: const Key('fallback-note'), style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      ],
      const SizedBox(height: ZSpace.lg),
      FilledButton(key: const Key('sign-in'), onPressed: () => c.submitPhone(_phone.text), child: Text(s['getCode'])),
      const SizedBox(height: ZSpace.md),
      Text(s['smsHint'], textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
    ]);
  }

  Widget _codeForm(Strings s, ThemeData theme) {
    final ch = c.challenge;
    final dead = c.codeDead;
    final left = c.resendSeconds;
    final error = _codeErrorText(s);
    final length = ch?.codeLength ?? 6;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s['codeTitle'], key: const Key('code-title'), style: theme.textTheme.headlineMedium),
      const SizedBox(height: ZSpace.sm),
      Text('${s['codeSentTo']} ${maskPhone(c.phone ?? '')}', key: const Key('code-sent-to'), style: theme.textTheme.bodyLarge?.copyWith(color: ZangarColors.of(context).muted)),
      const SizedBox(height: ZSpace.lg),
      TextField(
        key: const Key('code-field'),
        controller: _code,
        enabled: !dead,
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.oneTimeCode],
        maxLength: length,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 6),
        decoration: InputDecoration(labelText: s['codeLabel'], errorText: error, counterText: ''),
        onSubmitted: (v) => c.submitCode(v),
      ),
      if (_resent && error == null) ...[
        const SizedBox(height: ZSpace.sm),
        Text(s['resendSent'], key: const Key('resent-note'), style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      ],
      const SizedBox(height: ZSpace.lg),
      FilledButton(key: const Key('confirm'), onPressed: dead ? null : () => c.submitCode(_code.text), child: Text(s['confirm'])),
      const SizedBox(height: ZSpace.sm),
      if (left > 0)
        Text('${s['resendIn']} $left ${s['resendSecondsUnit']}', key: const Key('resend-wait'), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: ZangarColors.of(context).muted))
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
      TextButton(key: const Key('change-phone'), onPressed: c.editPhone, child: Text(s['changePhone'])),
    ]);
  }
}

class _LanguageSwitch extends StatelessWidget {
  const _LanguageSwitch({required this.current, required this.onChanged});
  final String current;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final code in const ['ru', 'kk', 'en'])
        Semantics(
          button: true,
          selected: code == current,
          label: code.toUpperCase(),
          excludeSemantics: true,
          child: InkWell(
            key: Key('lang-$code'),
            borderRadius: BorderRadius.circular(999),
            onTap: () => onChanged(code),
            child: Container(
              constraints: const BoxConstraints(minWidth: ZSpace.minTarget, minHeight: ZSpace.minTarget),
              alignment: Alignment.center,
              child: Text(
                code.toUpperCase(),
                style: TextStyle(fontWeight: code == current ? FontWeight.w800 : FontWeight.w500, color: code == current ? ZangarColors.of(context).primary : ZangarColors.of(context).muted),
              ),
            ),
          ),
        ),
    ]);
  }
}
