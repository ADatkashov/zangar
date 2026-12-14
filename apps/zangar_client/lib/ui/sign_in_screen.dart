import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';

import '../auth/auth_controller.dart';
import '../auth/phone.dart';
import 'ref_widgets.dart';
import 'strings.dart';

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
    final theme = Theme.of(context);
    final phase = c.phase;
    final busyPhase =
        phase == SignInPhase.connecting ||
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

    final showCode = phase == SignInPhase.codeEntry;
    return Scaffold(
      body: ZangarWaves.light(
        child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ZSpace.md,
                ZSpace.sm,
                ZSpace.md,
                0,
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: ZSpace.xs,
                children: [
                  if (showCode)
                    BackButton(
                      key: const Key('code-back'),
                      onPressed: c.editPhone,
                    )
                  else
                    const SizedBox.shrink(),
                  if (!busyPhase && onLanguage != null)
                    _LanguageSwitch(
                      current: s.sdkLocale,
                      onChanged: onLanguage!,
                    ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, bounds) => SingleChildScrollView(
                  padding: const EdgeInsets.all(ZSpace.lg),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 420,
                        minHeight: (bounds.maxHeight - 2 * ZSpace.lg).clamp(
                          0.0,
                          double.infinity,
                        ),
                      ),
                      child: showCode
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                body,
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: ZSpace.lg,
                                  ),
                                  child: RefGradientButton(
                                    buttonKey: const Key('confirm'),
                                    onPressed: c.codeDead
                                        ? null
                                        : () => c.submitCode(_code.text),
                                    label: s['confirm'],
                                  ),
                                ),
                              ],
                            )
                          : Align(
                              alignment: busyPhase
                                  ? Alignment.center
                                  : Alignment.topCenter,
                              child: body,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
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
      const _BrandHeader(),
      const SizedBox(height: ZSpace.lg),
      Text(s['phoneTitle'], key: const Key('welcome-title'), style: refText(context, size: 26, weight: FontWeight.w800, height: 1.2), textAlign: TextAlign.center),
      const SizedBox(height: ZSpace.sm),
      Text(s['phoneBody'], style: refText(context, size: 14, weight: FontWeight.w500, color: ZHomeColors.of(context).hint, height: 1.4), textAlign: TextAlign.center),
      const SizedBox(height: ZSpace.lg),
      Padding(padding: const EdgeInsets.only(left: 4, bottom: 6), child: Text(s['phoneLabel'], style: refText(context, size: 13, weight: FontWeight.w700))),
      TextField(
        key: const Key('phone-field'),
        controller: _phone,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.telephoneNumber],
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()\-]'))],
        style: refText(context, size: 16, weight: FontWeight.w600),
        decoration: InputDecoration(
          hintText: s['phoneHint'],
          filled: true,
          fillColor: ZHomeColors.of(context).card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: ZHomeColors.of(context).cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: ZHomeColors.of(context).cardBorder)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: ZHomeColors.of(context).accent, width: 1.6)),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 12, right: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const KzFlag(),
              const SizedBox(width: 8),
              Text('+7', style: refText(context, size: 16, weight: FontWeight.w700)),
              const SizedBox(width: 10),
              Container(width: 1, height: 24, color: ZHomeColors.of(context).cardBorder),
            ]),
          ),
          errorText: error,
        ),
        onSubmitted: (v) => c.submitPhone(v),
      ),
      if (c.browserFallback) ...[
        const SizedBox(height: ZSpace.sm),
        Text(s['browserFallbackNote'], key: const Key('fallback-note'), style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      ],
      const SizedBox(height: ZSpace.lg),
      RefGradientButton(buttonKey: const Key('sign-in'), onPressed: () => c.submitPhone(_phone.text), label: s['getCode']),
      const SizedBox(height: ZSpace.md),
      Row(children: [
        const Expanded(child: Divider()),
        Padding(padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm), child: Text(s['orDivider'])),
        const Expanded(child: Divider()),
      ]),
      const SizedBox(height: ZSpace.sm),
      RefSoftButton(buttonKey: const Key('passkey-sign-in'), onPressed: c.signIn, icon: Icons.vpn_key_outlined, label: s['passkeySignIn'], height: 52),
      const SizedBox(height: ZSpace.md),
      Text(s['smsHint'], textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      const SizedBox(height: ZSpace.md),
      Container(
        key: const Key('safe-login-note'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: ZHomeColors.of(context).accentSoft.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: ZHomeColors.of(context).accentSoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.verified_user_outlined, color: ZHomeColors.of(context).accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['safeLoginTitle'], style: refText(context, size: 14, weight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(s['safeLoginBody'], style: refText(context, size: 12, weight: FontWeight.w500, color: ZHomeColors.of(context).hint, height: 1.35)),
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget _codeForm(Strings s, ThemeData theme) {
    final ch = c.challenge;
    final dead = c.codeDead;
    final left = c.resendSeconds;
    final error = _codeErrorText(s);
    final length = ch?.codeLength ?? 6;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s['codeTitle'],
          key: const Key('code-title'),
          style: refText(context, size: 26, weight: FontWeight.w800, height: 1.2),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: ZSpace.sm),
        Text(
          '${s['codeSentTo']} ${maskPhone(c.phone ?? '')}',
          key: const Key('code-sent-to'),
          style: theme.textTheme.bodyLarge?.copyWith(
            color: ZangarColors.of(context).muted,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: ZSpace.lg),
        _SmsCodeField(
          controller: _code,
          focusNode: _codeFocus,
          length: length,
          label: s['codeLabel'],
          error: error,
          enabled: !dead,
          onSubmitted: c.submitCode,
        ),
        if (_resent && error == null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(
            s['resendSent'],
            key: const Key('resent-note'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: ZangarColors.of(context).muted,
            ),
          ),
        ],
        const SizedBox(height: ZSpace.md),
        if (left > 0)
          Text(
            '${s['resendIn']} $left ${s['resendSecondsUnit']}',
            key: const Key('resend-wait'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: ZangarColors.of(context).muted,
            ),
          )
        else
          RefSoftButton(
            buttonKey: const Key('resend'),
            onPressed: c.busy
                ? null
                : () async {
                    await c.resendCode();
                    if (mounted && c.codeError == null) {
                      setState(() => _resent = true);
                    }
                  },
            label: s['resend'],
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            key: const Key('change-phone'),
            onPressed: c.editPhone,
            child: Text(s['changePhone']),
          ),
        ),
      ],
    );
  }
}

/// The boxes are visual only. One editable field owns focus, paste, input
/// formatting, SMS autofill and the accessible value.
class _SmsCodeField extends StatelessWidget {
  const _SmsCodeField({
    required this.controller,
    required this.focusNode,
    required this.length,
    required this.label,
    required this.error,
    required this.enabled,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final int length;
  final String label;
  final String? error;
  final bool enabled;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final digitStyle = theme.textTheme.titleLarge!.copyWith(
      fontFamily: 'Inter',
    );
    const gap = ZSpace.sm;

    return LayoutBuilder(
      builder: (context, bounds) {
        final width = (bounds.maxWidth - gap * (length - 1)) / length;
        final scaledSize = MediaQuery.textScalerOf(context)
            .scale(digitStyle.fontSize!);
        final showSlots = width >= 36 && scaledSize <= width - 8;
        final input = TextField(
          key: const Key('code-field'),
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: length,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          showCursor: !showSlots,
          style: showSlots
              ? digitStyle.copyWith(
                  color: Colors.transparent,
                  letterSpacing: width + gap - scaledSize * 0.6,
                )
              : digitStyle,
          decoration: showSlots
              ? const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  filled: false,
                  counterText: '',
                )
              : InputDecoration(
                  labelText: label,
                  counterText: '',
                  errorText: error,
                ),
          onSubmitted: onSubmitted,
        );
        if (!showSlots) return input;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ExcludeSemantics(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([controller, focusNode]),
                    builder: (context, _) {
                      final value = controller.value;
                      final cursor = value.selection.isValid
                          ? value.selection.extentOffset
                          : value.text.length;
                      return Row(
                        children: [
                          for (var i = 0; i < length; i++) ...[
                            if (i > 0) const SizedBox(width: gap),
                            Expanded(
                              child: Container(
                                height: 60,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: colors.card,
                                  borderRadius: BorderRadius.circular(
                                    ZSpace.radius,
                                  ),
                                  border: Border.all(
                                    width: enabled && focusNode.hasFocus && i == cursor.clamp(0, length - 1) ? 1.8 : 1,
                                    color: error != null
                                        ? colors.danger
                                        : enabled &&
                                              focusNode.hasFocus &&
                                              i == cursor.clamp(0, length - 1)
                                        ? colors.primary
                                        : colors.outline,
                                  ),
                                ),
                                child: Text(
                                  i < value.text.length ? value.text[i] : '',
                                  style: digitStyle.copyWith(
                                    color: enabled ? colors.ink : colors.muted,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
                Positioned.fill(
                  child: Semantics(label: label, child: input),
                ),
              ],
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: ZSpace.xs),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.danger,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Gem mark + wordmark header of the auth screens.
class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) => Column(children: [
        const ZangarGemMark(size: 76),
        Text('ZANGAR', textScaler: TextScaler.noScaling, style: refText(context, size: 28, weight: FontWeight.w800, color: ZHomeColors.of(context).logoText, height: 1.1)),
      ]);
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
