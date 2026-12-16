import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'controller.dart';
import 'phone.dart';
import 'strings.dart';

/// The two in-app sign-in screens (ADR-009) as one widget: phone number, then the SMS code. Sits inside the app's own sign-in page
/// below its title. Behaviour lives in [PhoneSignInController]; the server decides every rule.
class PhoneSignInView extends StatefulWidget {
  const PhoneSignInView({super.key, required this.controller});

  final PhoneSignInController controller;

  @override
  State<PhoneSignInView> createState() => _PhoneSignInViewState();
}

class _PhoneSignInViewState extends State<PhoneSignInView> {
  final _phone = TextEditingController();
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
    final z = ZangarColors.of(context);
    final err = c.phoneError;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const Key('phone-field'),
        controller: _phone,
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumber],
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ()\-]'))],
        decoration: InputDecoration(labelText: s['phoneLabel'], hintText: s['phoneHint']),
        onSubmitted: (v) => c.submitPhone(v),
      ),
      if (err != null) ...[
        const SizedBox(height: ZSpace.sm),
        Text(s.errorFor(err), key: const Key('phone-error'), style: TextStyle(color: z.danger)),
      ],
      const SizedBox(height: ZSpace.md),
      FilledButton(key: const Key('phone-submit'), onPressed: () => c.submitPhone(_phone.text), child: Text(s['getCode'])),
    ]);
  }

  Widget _codeForm(BuildContext context, PhoneSignInStrings s) {
    final z = ZangarColors.of(context);
    final ch = c.challenge;
    final err = c.codeError;
    final wait = c.resendSeconds;
    final dead = c.codeDead;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.format('codeSentTo', {'phone': maskPhone(c.phone ?? '')}), key: const Key('code-sent-to')),
      const SizedBox(height: ZSpace.md),
      if (!dead)
        // Adaptive OTP cells (refs 2/3 line): the cell count follows the server
        // challenge length, digits print into the cells; the real field stays
        // underneath (invisible) so paste, SMS autofill (oneTimeCode) and the
        // numeric keyboard keep working. Tapping a cell focuses the field.
        Semantics(
          label: s['codeLabel'],
          excludeSemantics: true,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final len = ch?.codeLength ?? 6;
              const spacing = 8.0;
              final cellW = ((constraints.maxWidth - spacing * (len - 1)) / len).clamp(30.0, 56.0);
              return SizedBox(
                height: 52,
                child: Stack(
                  children: [
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _code,
                      builder: (context, value, _) => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < len; i++) ...[
                            if (i > 0) const SizedBox(width: spacing),
                            Container(
                              key: Key('code-cell-$i'),
                              width: cellW,
                              height: 52,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: z.card,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: err != null
                                      ? z.danger
                                      : (i <= value.text.length ? z.primary : z.outline),
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                i < value.text.length ? value.text[i] : '',
                                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: z.ink),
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
      const SizedBox(height: ZSpace.md),
      if (!dead) FilledButton(key: const Key('code-submit'), onPressed: () => c.submitCode(_code.text), child: Text(s['confirm'])),
      const SizedBox(height: ZSpace.sm),
      TextButton(
        key: const Key('resend'),
        onPressed: wait > 0 ? null : c.resendCode,
        child: Text(wait > 0 ? s.format('resendIn', {'s': '$wait'}) : (dead ? s['newCode'] : s['resend'])),
      ),
      TextButton(key: const Key('edit-phone'), onPressed: c.editPhone, child: Text(s['editPhone'])),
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
