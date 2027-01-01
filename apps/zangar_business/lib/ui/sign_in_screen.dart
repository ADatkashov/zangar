import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../auth/biz_auth.dart';
import '../onboarding/onboarding_text.dart';
import '../shell/app_settings.dart';
import 'biz_wordmark.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.auth, this.settings});
  final BizAuth auth;
  final AppSettings? settings;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final PhoneSignInController _flow = PhoneSignInController(
    requestCode: widget.auth.session.requestPhoneCode,
    verifyCode: widget.auth.session.verifyPhoneCode,
    onSignedIn: widget.auth.completeNative,
    onBrowserFallback: widget.auth.signIn,
  );
  final _number = PhoneFieldController();
  final _code = TextEditingController();
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_flow.phase == PhoneSignInPhase.codeEntry) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _flow.dispose();
    _number.dispose();
    _code.dispose();
    super.dispose();
  }

  String text(String key) => onboardingText(context, key);

  void _submitPhone() {
    // Complete numbers go out as E.164; an incomplete one is rejected locally with the shared error.
    _code.clear();
    _flow.submitPhone(_number.e164 ?? _number.text);
  }

  void _editPhone() {
    _code.clear();
    _flow.editPhone();
  }

  /// Frame 127:140469 shows the destination grouped («+7 700 123 45 67»); other
  /// formats stay as the server returned them.
  String _groupPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (phone.startsWith('+7') && digits.length == 11) {
      final n = digits.substring(1);
      return '+7 ${n.substring(0, 3)} ${n.substring(3, 6)} ${n.substring(6, 8)} ${n.substring(8)}';
    }
    return phone;
  }

  String _error(NativeSignInError error) => text(switch (error) {
    NativeSignInError.invalidPhone => 'invalid_phone',
    NativeSignInError.invalidCode => 'invalid',
    NativeSignInError.expired => 'expired',
    NativeSignInError.tooManyAttempts => 'too_many_attempts',
    NativeSignInError.rateLimited => 'rate_limited',
    _ => 'offline',
  });

  Widget _language(ZV31 z) => PopupMenuButton<String>(
    tooltip: onboardingText(context, 'language'),
    onSelected: (language) => widget.settings?.setLanguage(language),
    itemBuilder: (context) => [
      for (final language in AppSettings.languages) PopupMenuItem(value: language, child: Text(language.toUpperCase())),
    ],
    child: Container(
      constraints: const BoxConstraints(minHeight: 40, minWidth: 78),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        border: Border.all(color: z.controlBorder),
        borderRadius: BorderRadius.circular(z.radiusControl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.translate, size: 18, color: z.ink),
          const SizedBox(width: 6),
          Text(Localizations.localeOf(context).languageCode.toUpperCase(), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
        ],
      ),
    ),
  );

  List<Widget> _phoneInput(ZV31 z, bool busy) => [
    Text(text('loginPhone'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
    const SizedBox(height: 6),
    ZangarPhoneField(
      controller: _number,
      enabled: !busy,
      onSubmitted: (_) => _submitPhone(),
      style: PhoneFieldStyle(
        fill: z.surface,
        border: z.controlBorder,
        focusBorder: z.primary,
        radius: z.radiusControl,
        height: 56,
        text: ZV31Text.subtitle.copyWith(color: z.ink),
        dividerColor: z.divider,
      ),
    ),
  ];

  /// The server's number of cells; the real field lies over them so paste and SMS autofill keep working.
  Widget _otpInput(ZV31 z, int length, bool busy) => AutofillGroup(
    child: Stack(
      alignment: Alignment.center,
      children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _code,
          builder: (context, input, _) => ExcludeSemantics(
            child: Row(
              children: [
                for (var slot = 0; slot < length; slot++) ...[
                  if (slot > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 60,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(z.radiusControl),
                        border: Border.all(
                          color: _flow.codeError != null
                              ? z.dangerFg
                              : slot == input.text.length
                              ? z.primary
                              : z.controlBorder,
                        ),
                      ),
                      child: slot < input.text.length
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(input.text[slot], style: ZV31Text.title.copyWith(color: z.ink)),
                            )
                          : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        SizedBox(
          height: 60,
          child: TextField(
            key: const Key('code-field'),
            controller: _code,
            enabled: !busy,
            autofocus: true,
            showCursor: false,
            style: const TextStyle(color: Colors.transparent),
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(length)],
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              filled: false,
            ),
            onSubmitted: _flow.submitCode,
          ),
        ),
      ],
    ),
  );

  Widget _resend(ZV31 z, bool busy) {
    final wait = _flow.resendSeconds;
    if (wait > 0) {
      final clock = '${wait ~/ 60}:${(wait % 60).toString().padLeft(2, '0')}';
      return Text(
        text('resendWait').replaceAll('{t}', clock),
        key: const Key('resend-wait'),
        style: ZV31Text.caption.copyWith(color: z.inkMuted),
      );
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        key: const Key('resend'),
        onPressed: busy
            ? null
            : () {
                _code.clear();
                _flow.resendCode();
              },
        child: Text(text('resend')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: ListenableBuilder(listenable: Listenable.merge([_flow, _number]), builder: (context, _) => _page(context)),
  );

  Widget _page(BuildContext context) {
    final z = ZV31.of(context);
    final auth = widget.auth;
    final strings = Strings.of(context);
    final busy = _flow.busy || auth.phase == BizAuthPhase.signingIn;
    final otp = _flow.phase == PhoneSignInPhase.codeEntry || _flow.phase == PhoneSignInPhase.verifying;
    final err = otp ? _flow.codeError : _flow.phoneError;
    final status = switch (auth.phase) {
      BizAuthPhase.cancelled => strings['signInCancelled'],
      BizAuthPhase.failed => strings['signInFailed'],
      BizAuthPhase.sessionExpired => strings['sessionExpired'],
      _ => _flow.phase == PhoneSignInPhase.failed ? text('offline') : null,
    };
    // The code page is a state of this screen: system back returns to the phone form, and is ignored while checking.
    return PopScope<Object?>(
      canPop: !otp,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && otp && !busy) _editPhone();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (busy) const LinearProgressIndicator(),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, otp ? 4 : 24, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (otp)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Transform.translate(
                            offset: const Offset(-12, 0),
                            child: IconButton(
                              key: const Key('otp-back'),
                              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                              icon: Icon(Icons.arrow_back, color: z.ink),
                              onPressed: busy ? null : _editPhone,
                            ),
                          ),
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: BizWordmark(markHeight: 21, color: z.ink, mark: z.primary, badge: z.primary, badgeText: z.onPrimary),
                              ),
                            ),
                            if (widget.settings != null) ...[const SizedBox(width: 12), _language(z)],
                          ],
                        ),
                      SizedBox(height: otp ? 8 : 44),
                      Semantics(
                        header: true,
                        child: Text(text(otp ? 'otp' : 'signIn'), style: ZV31Text.headline.copyWith(color: z.ink)),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        otp ? '${text('otpHint')} ${_groupPhone(_flow.phone ?? '')}' : text('signInHint'),
                        style: ZV31Text.body.copyWith(color: z.inkMuted),
                      ),
                      const SizedBox(height: 16),
                      if (status != null) ...[
                        Text(status, key: const Key('sign-in-note'), style: ZV31Text.body.copyWith(color: z.ink)),
                        const SizedBox(height: 12),
                      ],
                      if (otp) ...[
                        if (!_flow.codeDead && _flow.challenge != null)
                          Semantics(label: text('otpCode'), child: _otpInput(z, _flow.challenge!.codeLength, busy)),
                      ] else
                        ..._phoneInput(z, busy),
                      if (err != null) ...[
                        const SizedBox(height: 8),
                        Semantics(liveRegion: true, child: Text(_error(err), style: ZV31Text.body.copyWith(color: z.dangerFg))),
                      ],
                      if (otp) ...[
                        const SizedBox(height: 12),
                        _resend(z, busy),
                        const SizedBox(height: 12),
                        Center(
                          child: TextButton(
                            key: const Key('edit-phone'),
                            onPressed: busy ? null : _editPhone,
                            child: Text(text('changePhone')),
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 16),
                        // The frame draws no passkey entry; the sign-in method exists, so it stays as a quiet link.
                        Center(
                          child: TextButton.icon(
                            key: const Key('passkey-sign-in'),
                            onPressed: busy ? null : auth.signInWithPasskey,
                            icon: const Icon(Icons.key_outlined),
                            label: Text(text('passkey')),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: otp
                    ? FilledButton(
                        key: const Key('code-submit'),
                        onPressed: busy || _flow.codeDead ? null : () => _flow.submitCode(_code.text),
                        child: Text(text('verifyCode')),
                      )
                    : FilledButton(
                        key: const Key('phone-submit'),
                        onPressed: busy || !_number.isValid ? null : _submitPhone,
                        child: Text(text('getCode')),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
