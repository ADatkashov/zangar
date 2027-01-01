import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../dispute_v31.dart' show v31Scope;
import '../../v31_tabs.dart' show v31PhoneWidth;

/// Parts of the phone promo code and campaign screens (Figma 9630:426786, not owner-accepted).
bool marketingPhone(BuildContext context) => MediaQuery.sizeOf(context).width < v31PhoneWidth;

/// `V3/AppBar`, type Back, with the key the screen's tests and walkers use on the back button.
class _PhoneBar extends StatelessWidget {
  const _PhoneBar({required this.title, required this.backKey});
  final String title;
  final Key backKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(spacing: 4, children: [
        ZV31IconButton(
          key: backKey,
          glyph: ZV31Glyph.arrowLeft,
          label: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.subtitle.copyWith(color: z.ink)),
          ),
        ),
        const SizedBox(width: 48),
      ]),
    );
  }
}

/// A pushed phone screen: the back bar over [child].
class PhonePage extends StatelessWidget {
  const PhonePage({super.key, required this.title, required this.backKey, required this.child});
  final String title;
  final Key backKey;
  final Widget child;

  @override
  Widget build(BuildContext context) => v31Scope(
    (context) => Scaffold(
      backgroundColor: ZV31.of(context).bg,
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _PhoneBar(title: title, backKey: backKey),
          Expanded(child: child),
        ]),
      ),
    ),
  );
}

const phoneBodyPadding = EdgeInsets.fromLTRB(20, 4, 20, 16);

/// The 16 px line of the frames: the code, a block title, a dialog title.
class PhoneHeading extends StatelessWidget {
  const PhoneHeading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink, fontWeight: FontWeight.w400)));
}

class PhoneNote extends StatelessWidget {
  const PhoneNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted));
}

/// The `fact` row: a muted label and its value on the right.
class PhoneFact extends StatelessWidget {
  const PhoneFact(this.label, this.value, {super.key});
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
        Expanded(child: Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted))),
        Expanded(child: Text(value, textAlign: TextAlign.end, style: ZV31Text.labelLg.copyWith(color: z.ink, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

/// `V3/Button`, size M, full width; [buttonKey] stays on the Material button itself.
class PhoneButton extends StatelessWidget {
  const PhoneButton(this.label, {required this.onPressed, this.buttonKey, this.primary = true}) : super(key: null);
  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    const size = Size.fromHeight(48);
    final text = Text(label, textAlign: TextAlign.center);
    return primary
        ? FilledButton(key: buttonKey, style: FilledButton.styleFrom(minimumSize: size), onPressed: onPressed, child: text)
        : OutlinedButton(key: buttonKey, style: OutlinedButton.styleFrom(minimumSize: size), onPressed: onPressed, child: text);
  }
}

/// The empty and error states of the lists: a line and one primary button in the upper third.
class PhoneState extends StatelessWidget {
  const PhoneState({super.key, required this.title, this.message, this.action});
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 120, 20, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Text(title, textAlign: TextAlign.center, style: ZV31Text.subtitle.copyWith(color: z.ink, fontWeight: FontWeight.w400)),
        if (message != null) Text(message!, textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ?action,
      ]),
    );
  }
}

/// `dialog` of the frames: title, text, fields, then the action over the way back, both full width.
class PhoneDialog extends StatelessWidget {
  const PhoneDialog({super.key, required this.title, required this.message, required this.action, required this.back, this.fields = const []});
  final String title, message;
  final Widget action, back;
  final List<Widget> fields;

  @override
  Widget build(BuildContext context) => v31Scope((context) {
    final z = ZV31.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: z.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusControl)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [PhoneHeading(title), PhoneNote(message), ...fields, action, back],
        ),
      ),
    );
  });
}
