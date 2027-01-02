import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'controller.dart';
import 'phone.dart';
import 'phone_field.dart';
import 'strings.dart';

/// The two in-app sign-in screens (ADR-009) as one widget: phone number, then the SMS code. Sits inside the app's own sign-in page
/// below its title. Behaviour lives in [PhoneSignInController]; the server decides every rule.
/// Optional look of the SMS-code step. The defaults reproduce the original compact layout, so apps
/// that do not pass one are unchanged (Pro uses it for the large-cell reference layout).
class PhoneCodeStyle {
  const PhoneCodeStyle({
    this.showSentLine = true,
    this.cellHeight = 52,
    this.cellMaxWidth = 56,
    this.cellRadius = 12,
    this.confirmLabelKey = 'confirm',
    this.stackedResend = false,
    this.phonePill = false,
    this.confirmStyle,
    this.activeBorder,
    this.cellText,
    this.dockConfirm = false,
    this.showEditPhone = true,
  });

  /// "Код отправлен на +7 ••• ••• •• 03" above the cells.
  final bool showSentLine;
  final double cellHeight, cellMaxWidth, cellRadius;
  final String confirmLabelKey;

  /// "Не получили код?" with the resend link below it (instead of one text button).
  final bool stackedResend;

  /// The masked number as a tappable pill (edit number) instead of the "Изменить номер" text button.
  final bool phonePill;
  final ButtonStyle? confirmStyle;
  final Color? activeBorder;
  final TextStyle? cellText;

  /// The confirm button stands at the foot, below the resend line, and waits for the whole code. The host gives the
  /// view a bounded height (the code page does, as the phone form does for `dockSubmit`).
  final bool dockConfirm;

  /// The edit-number control. A host with its own back button to the phone form can drop it.
  final bool showEditPhone;
}

class PhoneSignInView extends StatefulWidget {
  const PhoneSignInView({
    super.key,
    required this.controller,
    this.fieldStyle = const PhoneFieldStyle(),
    this.showLabel = true,
    this.continueLabelKey = 'getCode',
    this.submitStyle,
    this.submitIcon,
    this.submitGap = ZSpace.md,
    this.dockSubmit = false,
    this.codeStyle = const PhoneCodeStyle(),
  });

  final PhoneSignInController controller;

  /// Per-app look of the phone box (colours, radius, height) from that app's design reference.
  final PhoneFieldStyle fieldStyle;

  /// Label above the box ("Номер телефона"); some references have none.
  final bool showLabel;

  /// Key in [PhoneSignInStrings] of the primary button text.
  final String continueLabelKey;
  final ButtonStyle? submitStyle;
  final IconData? submitIcon;

  /// Space between the phone box and the primary button (additive; default keeps every app as is).
  final double submitGap;

  /// Puts the phone step's button at the foot of the height the parent gives (additive; the parent must bound it).
  final bool dockSubmit;

  /// Look of the SMS-code step; the default is the original layout.
  final PhoneCodeStyle codeStyle;

  @override
  State<PhoneSignInView> createState() => _PhoneSignInViewState();
}

class _PhoneSignInViewState extends State<PhoneSignInView> {
  final _phone = PhoneFieldController();
  final _code = TextEditingController();
  Timer? _tick;

  PhoneSignInController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_onChange);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && c.phase == PhoneSignInPhase.codeEntry) setState(() {});
    });
  }

  void _onChange() {
    // a new code screen starts with an empty field; a wrong code keeps what was typed so it can be corrected
    if (c.phase != PhoneSignInPhase.codeEntry && c.phase != PhoneSignInPhase.verifying) _code.clear();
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
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = PhoneSignInStrings.of(context);
        return switch (c.phase) {
          PhoneSignInPhase.sendingCode => _busy(s['sending']),
          PhoneSignInPhase.verifying => _busy(s['verifying']),
          PhoneSignInPhase.codeEntry => _codeForm(context, s),
          PhoneSignInPhase.failed => _failed(context, s),
          PhoneSignInPhase.phone => _phoneForm(context, s),
        };
      },
    );
  }

  Widget _busy(String text) => Column(mainAxisSize: MainAxisSize.min, children: [
        const CircularProgressIndicator(key: Key('phone-signin-progress')),
        const SizedBox(height: ZSpace.md),
        Text(text, key: const Key('phone-signin-status'), textAlign: TextAlign.center),
      ]);

  Widget _phoneForm(BuildContext context, PhoneSignInStrings s) {
    final err = c.phoneError;
    final v = widget;
    return Column(mainAxisSize: v.dockSubmit ? MainAxisSize.max : MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (v.showLabel)
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(s['phoneLabel'], style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        ),
      ZangarPhoneField(
        controller: _phone,
        style: v.fieldStyle,
        semanticLabel: s['phoneLabel'],
        errorText: err == null ? null : s.errorFor(err),
        onChanged: () => setState(() {}),
        onSubmitted: (_) => _submit(),
      ),
      SizedBox(height: v.submitGap),
      if (v.dockSubmit) const Spacer(),
      ListenableBuilder(
        listenable: _phone,
        builder: (context, _) {
          final label = Text(s[v.continueLabelKey]);
          return FilledButton(
            key: const Key('phone-submit'),
            style: v.submitStyle,
            // Enabled only for a complete number; the server still validates it again.
            onPressed: _phone.isValid ? _submit : null,
            child: v.submitIcon == null
                ? label
                : Row(mainAxisSize: MainAxisSize.min, children: [label, const SizedBox(width: 10), Icon(v.submitIcon, size: 22)]),
          );
        },
      ),
    ]);
  }

  void _submit() => c.submitPhone(_phone.e164 ?? _phone.text);

  Widget _codeForm(BuildContext context, PhoneSignInStrings s) {
    final z = ZangarColors.of(context);
    final ch = c.challenge;
    final err = c.codeError;
    final wait = c.resendSeconds;
    final dead = c.codeDead;
    final cs = widget.codeStyle;
    final confirm = ValueListenableBuilder<TextEditingValue>(
      valueListenable: _code,
      builder: (context, value, _) => FilledButton(
        key: const Key('code-submit'),
        style: cs.confirmStyle,
        onPressed: cs.dockConfirm && value.text.length < (ch?.codeLength ?? 6) ? null : () => c.submitCode(_code.text),
        child: Text(s[cs.confirmLabelKey]),
      ),
    );
    return Column(mainAxisSize: cs.dockConfirm ? MainAxisSize.max : MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (cs.showSentLine) ...[
        Text(s.format('codeSentTo', {'phone': maskPhone(c.phone ?? '')}), key: const Key('code-sent-to')),
        const SizedBox(height: ZSpace.md),
      ],
      if (!dead)
        // Adaptive OTP cells (refs 2/3 line): the cell count follows the server
        // challenge length, digits print into the cells; the real field stays
        // underneath (invisible) so paste, SMS autofill (oneTimeCode) and the
        // numeric keyboard keep working. Tapping a cell focuses the field.
        Semantics(
          label: s['codeLabel'],
          excludeSemantics: true,
          child: Builder(
            builder: (context) {
              final len = ch?.codeLength ?? 6;
              const spacing = 8.0;
              return SizedBox(
                height: cs.cellHeight,
                child: Stack(
                  children: [
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _code,
                      builder: (context, value, _) => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < len; i++) ...[
                            if (i > 0) const SizedBox(width: spacing),
                            Flexible(
                              child: Container(
                                key: Key('code-cell-$i'),
                                constraints: BoxConstraints(maxWidth: cs.cellMaxWidth),
                                height: cs.cellHeight,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: z.card,
                                  borderRadius: BorderRadius.circular(cs.cellRadius),
                                  border: Border.all(
                                    color: err != null
                                        ? z.danger
                                        : (i <= value.text.length ? (cs.activeBorder ?? z.primary) : z.outline),
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  i < value.text.length ? value.text[i] : '',
                                  style: cs.cellText ?? TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: z.ink),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0,
                        child: TextField(
                          key: const Key('code-field'),
                          controller: _code,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          autofocus: true,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(ch?.codeLength ?? 6)],
                          decoration: const InputDecoration(border: InputBorder.none),
                          onSubmitted: (v) => c.submitCode(v),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      if (err != null) ...[
        const SizedBox(height: ZSpace.sm),
        Text(s.errorFor(err), key: const Key('code-error'), style: TextStyle(color: z.danger)),
      ],
      SizedBox(height: cs.dockConfirm ? ZSpace.sm : widget.submitGap),
      if (!dead && !cs.dockConfirm) confirm,
      if (!cs.dockConfirm) const SizedBox(height: ZSpace.sm),
      if (cs.stackedResend) ...[
        ...[
          Center(child: Text(s['noCode'], key: const Key('no-code'), style: TextStyle(color: z.ink, fontSize: 17))),
          TextButton(
            key: const Key('resend'),
            onPressed: wait > 0 ? null : c.resendCode,
            child: Text(
              wait > 0 ? s.format('resendIn', {'s': '$wait'}) : (dead ? s['newCode'] : s['resend']),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                decoration: wait > 0 ? null : TextDecoration.underline,
              ),
            ),
          ),
        ],
      ] else
        Align(
          alignment: cs.dockConfirm ? AlignmentDirectional.centerStart : Alignment.center,
          child: TextButton(
            key: const Key('resend'),
            style: cs.dockConfirm ? TextButton.styleFrom(padding: EdgeInsets.zero) : null,
            onPressed: wait > 0 ? null : c.resendCode,
            child: Text(wait > 0 ? s.format('resendIn', {'s': '$wait'}) : (dead ? s['newCode'] : s['resend'])),
          ),
        ),
      if (cs.phonePill)
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.xl),
          child: Center(
            child: Material(
              color: z.primary.withValues(alpha: .08),
              shape: const StadiumBorder(),
              child: InkWell(
                key: const Key('edit-phone'),
                customBorder: const StadiumBorder(),
                onTap: c.editPhone,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                  child: Semantics(
                    label: s['editPhone'],
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.phone_outlined, size: 24, color: z.ink),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(maskPhone(c.phone ?? ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 19, color: z.ink)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        )
      else if (cs.showEditPhone)
        TextButton(key: const Key('edit-phone'), onPressed: c.editPhone, child: Text(s['editPhone'])),
      if (cs.dockConfirm) ...[const Spacer(), if (!dead) confirm],
    ]);
  }

  Widget _failed(BuildContext context, PhoneSignInStrings s) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s['failedTitle'], key: const Key('phone-signin-failed'), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: ZSpace.sm),
      Text(s['errNetwork']),
      const SizedBox(height: ZSpace.md),
      FilledButton(key: const Key('phone-signin-retry'), onPressed: c.retry, child: Text(s['retry'])),
    ]);
  }
}
