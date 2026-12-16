import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../auth/biz_auth.dart';
import '../onboarding/onboarding_frame.dart';
import '../onboarding/onboarding_text.dart';
import '../shell/app_settings.dart';
import 'strings.dart';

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
  final _number = TextEditingController();
  final _code = TextEditingController();
  Timer? _clock;
  String _country = 'KZ';

  static const _prefixes = {'KZ': '+7', 'RU': '+7', 'KG': '+996', 'UZ': '+998'};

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
    final raw = _number.text.trim();
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final prefix = _prefixes[_country]!;
    _code.clear();
    _flow.submitPhone(
      raw.startsWith('+') || (prefix == '+7' && digits.length == 11)
          ? raw
          : '$prefix$digits',
    );
  }

  void _editPhone() {
    _code.clear();
    _flow.editPhone();
  }

  /// Ref 03 shows the destination grouped («+7 700 123 45 67»); other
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

  Widget _language() => PopupMenuButton<String>(
    tooltip: onboardingText(context, 'language'),
    // Ref 02: white pill with the violet globe.
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language, size: 20, color: Color(0xFF7025EF)),
            const SizedBox(width: 6),
            Text(
              Localizations.localeOf(context).languageCode.toUpperCase(),
              style: const TextStyle(color: Color(0xFF7025EF), fontWeight: FontWeight.w700),
            ),
            const Icon(Icons.arrow_drop_down, color: Color(0xFF7025EF)),
          ],
        ),
      ),
    ),
    onSelected: (language) => widget.settings?.setLanguage(language),
    itemBuilder: (context) => [
      for (final language in AppSettings.languages)
        PopupMenuItem(value: language, child: Text(language.toUpperCase())),
    ],
  );

  Widget _phoneInput(bool busy) {
    // Ref 02: external label over one boxed field — country selector,
    // divider, national number.
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            text('loginPhone'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              DropdownButton<String>(
                value: _country,
                underline: const SizedBox.shrink(),
                onChanged: busy
                    ? null
                    : (value) {
                        if (value != null) setState(() => _country = value);
                      },
                items: [
                  for (final entry in _prefixes.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text('${entry.key} ${entry.value}'),
                    ),
                ],
              ),
              Container(width: 1, height: 28, color: scheme.outlineVariant),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('phone-field'),
                  controller: _number,
                  enabled: !busy,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ()\-]')),
                    if (_prefixes[_country] == '+7')
                      TextInputFormatter.withFunction(_formatNationalNumber),
                  ],
                  decoration: const InputDecoration(
                    hintText: '700 123 45 67',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                  onSubmitted: (_) => _submitPhone(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  TextEditingValue _formatNationalNumber(
    TextEditingValue oldValue,
    TextEditingValue value,
  ) {
    if (value.text.startsWith('+') ||
        !value.selection.isCollapsed ||
        value.selection.end != value.text.length) {
      return value;
    }
    final digits = value.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 10) return value;
    if (digits.length == oldValue.text.replaceAll(RegExp(r'\D'), '').length &&
        value.text.length < oldValue.text.length) {
      return value;
    }
    final grouped = [
      digits.substring(0, math.min(3, digits.length)),
      if (digits.length > 3) digits.substring(3, math.min(6, digits.length)),
      if (digits.length > 6) digits.substring(6, math.min(8, digits.length)),
      if (digits.length > 8) digits.substring(8),
    ].join(' ');
    return TextEditingValue(
      text: grouped,
      selection: TextSelection.collapsed(offset: grouped.length),
    );
  }

  Widget _otpInput(int length, bool busy) => AutofillGroup(
    child: Stack(
      alignment: Alignment.center,
      children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _code,
          builder: (context, input, _) => ExcludeSemantics(
            child: Row(
              children: [
                for (var slot = 0; slot < length; slot++)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: slot == math.min(input.text.length, length - 1)
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: slot < input.text.length
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                input.text[slot],
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 58,
          child: TextField(
            key: const Key('code-field'),
            controller: _code,
            enabled: !busy,
            autofocus: true,
            showCursor: false,
            style: const TextStyle(color: Colors.transparent),
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(length),
            ],
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
            ),
            onSubmitted: _flow.submitCode,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _flow,
    builder: (context, _) {
      final auth = widget.auth;
      final strings = Strings.of(context);
      final busy = _flow.busy || auth.phase == BizAuthPhase.signingIn;
      final otp =
          _flow.phase == PhoneSignInPhase.codeEntry ||
          _flow.phase == PhoneSignInPhase.verifying;
      final err = otp ? _flow.codeError : _flow.phoneError;
      final status = switch (auth.phase) {
        BizAuthPhase.cancelled => strings['signInCancelled'],
        BizAuthPhase.failed => strings['signInFailed'],
        BizAuthPhase.sessionExpired => strings['sessionExpired'],
        _ => _flow.phase == PhoneSignInPhase.failed ? text('offline') : null,
      };
      return OnboardingFrame(
        key: ValueKey(otp),
        title: text(otp ? 'otp' : 'signIn'),
        subtitle: otp
            ? '${text('otpHint')}\n${_groupPhone(_flow.phone ?? '')}'
            : text('signInHint'),
        onBack: otp && !busy ? _editPhone : null,
        trailing: otp || widget.settings == null ? null : _language(),
        children: [
          if (busy) const LinearProgressIndicator(),
          if (status != null) Text(status, key: const Key('sign-in-note')),
          if (otp) ...[
            if (!_flow.codeDead && _flow.challenge != null)
              Semantics(
                label: text('otpCode'),
                child: _otpInput(_flow.challenge!.codeLength, busy),
              ),
            TextButton(
              key: const Key('resend'),
              onPressed: busy || _flow.resendSeconds > 0
                  ? null
                  : () {
                      _code.clear();
                      _flow.resendCode();
                    },
              child: _flow.resendSeconds > 0
                  ? RichText(
                      text: TextSpan(
                        style: Theme.of(context).textTheme.bodyMedium,
                        children: [
                          TextSpan(
                            text: text('resendWait').split('{t}').first,
                          ),
                          TextSpan(
                            text:
                                '${(_flow.resendSeconds ~/ 60).toString().padLeft(2, '0')}:${(_flow.resendSeconds % 60).toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              color: Color(0xFF7025EF),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextSpan(text: text('resendWait').split('{t}').last),
                        ],
                      ),
                    )
                  : Text(text('resend')),
            ),
          ] else
            _phoneInput(busy),
          if (err != null)
            Semantics(
              liveRegion: true,
              child: Text(
                _error(err),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (otp) ...[
            OnboardingButton(
              key: const Key('code-submit'),
              label: text('verifyCode'),
              onPressed: busy || _flow.codeDead
                  ? null
                  : () => _flow.submitCode(_code.text),
            ),
            OnboardingButton(
              key: const Key('edit-phone'),
              label: text('changePhone'),
              onPressed: busy ? null : _editPhone,
              secondary: true,
            ),
            const OnboardingArt('otp'),
          ] else ...[
            OnboardingButton(
              key: const Key('phone-submit'),
              label: text('getCode'),
              onPressed: busy ? null : _submitPhone,
              icon: Icons.arrow_forward,
              iconAtEnd: true,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(text('or')),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
            ),
            OnboardingButton(
              label: text('passkey'),
              onPressed: busy ? null : auth.signIn,
              icon: Icons.key_outlined,
              secondary: true,
            ),
            const OnboardingArt('storefront'),
          ],
        ],
      );
    },
  );
}
