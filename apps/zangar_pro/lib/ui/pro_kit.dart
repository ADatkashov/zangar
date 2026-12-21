import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';


/// Shared building blocks for the pushed (non-tab) Pro screens of the references. Metrics are in dp
/// on the 512dp-wide reference canvas (1024px @2x).
class ProKit {
  const ProKit._();

  static const ctaGreen = Color(0xFF066E47);
  static const mint = Color(0xFFE6F4EC);
  static const mintDark = Color(0xFF173325);
  static const hairline = Color(0xFFE9E5E6);
  static const fieldLine = Color(0xFFDAD8D9);
  static const required = Color(0xFFC21A1A);

  static bool dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
  static Color mintOf(BuildContext c) => dark(c) ? mintDark : mint;
  static Color lineOf(BuildContext c) =>
      dark(c) ? ZangarColors.of(c).outline.withValues(alpha: 0.6) : hairline;
  static Color fieldLineOf(BuildContext c) =>
      dark(c) ? ZangarColors.of(c).outline : fieldLine;
  static Color ctaOf(BuildContext c) => dark(c) ? ZangarColors.of(c).primary : ctaGreen;
  static Color onCtaOf(BuildContext c) => dark(c) ? ZangarColors.of(c).onPrimary : Colors.white;

  /// Money in the references: groups of three separated by a regular space + «₸» («25 000 ₸»).
  static String money(int v) {
    final neg = v < 0;
    final s = v.abs().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
      b.write(s[i]);
    }
    return '${neg ? '-' : ''}$b ₸';
  }
}

/// Back arrow + title row of the pushed references. [height] is the row's height below the status bar.
class ProPushHeader extends StatelessWidget {
  const ProPushHeader({
    super.key,
    required this.title,
    this.height = 72,
    this.titleLeft = 80,
    this.arrowLeft = 18,
    this.titleSize = 24,
    this.subtitle,
    this.trailing,
    this.centered = false,
    this.onBack,
  });
  final String title;
  final String? subtitle;
  final double height;
  final double titleLeft;
  final double arrowLeft;
  final double titleSize;
  final Widget? trailing;
  final bool centered;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final titleW = Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: centered ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        fontFamily: 'Manrope',
        fontSize: titleSize,
        fontWeight: FontWeight.w700,
        color: z.ink,
        height: 1.15,
      ),
    );
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned(
            left: arrowLeft - 12,
            top: 0,
            bottom: 0,
            child: Center(
              child: IconButton(
                key: const Key('pro-back'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                icon: Icon(Icons.arrow_back, size: 28, color: z.ink),
              ),
            ),
          ),
          Positioned(
            left: centered ? 64 : titleLeft,
            right: centered ? 64 : (trailing == null ? 16 : 64),
            top: 0,
            bottom: 0,
            child: Align(
              alignment: centered ? Alignment.center : Alignment.centerLeft,
              child: subtitle == null
                  ? titleW
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titleW,
                        Text(
                          subtitle!,
                          style: TextStyle(fontSize: 16, color: z.muted, height: 1.3),
                        ),
                      ],
                    ),
            ),
          ),
          if (trailing != null)
            Positioned(right: 12, top: 0, bottom: 0, child: Center(child: trailing!)),
        ],
      ),
    );
  }
}

/// White rounded surface with the reference's hairline border and a very soft shadow.
class ProSurface extends StatelessWidget {
  const ProSurface({
    super.key,
    required this.child,
    this.radius = 20,
    this.color,
    this.padding = EdgeInsets.zero,
    this.border = true,
    this.shadow = true,
  });
  final Widget child;
  final double radius;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final bool border;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? z.card,
        borderRadius: BorderRadius.circular(radius),
        border: border ? Border.all(color: ProKit.lineOf(context)) : null,
        boxShadow: shadow && !ProKit.dark(context)
            ? const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 2))]
            : null,
      ),
      child: child,
    );
  }
}

/// Mint rounded tile with a glyph (the order/service marker of the references).
class ProIconTile extends StatelessWidget {
  const ProIconTile({
    super.key,
    required this.icon,
    this.size = 56,
    this.iconSize,
    this.radius,
    this.color,
    this.iconColor,
    this.circle = false,
  });
  final IconData icon;
  final double size;
  final double? iconSize;
  final double? radius;
  final Color? color;
  final Color? iconColor;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color ?? ProKit.mintOf(context),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius ?? size * 0.28),
      ),
      child: Icon(icon, size: iconSize ?? size * 0.5, color: iconColor ?? z.primary),
    );
  }
}

/// Filled emerald call-to-action (pill-ish, 56dp).
class ProCta extends StatelessWidget {
  const ProCta({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.height = 56,
    this.radius = 20,
    this.outlined = false,
    this.danger = false,
    this.fontSize = 20,
    this.tint = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final double height;
  final double radius;
  final bool outlined;
  final bool danger;
  final double fontSize;

  /// Mint fill with emerald text (the secondary action of the references).
  final bool tint;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final fg = danger
        ? z.danger
        : outlined || tint
        ? (ProKit.dark(context) ? z.primary : ProKit.ctaGreen)
        : ProKit.onCtaOf(context);
    final bg = outlined
        ? z.card
        : tint
        ? ProKit.mintOf(context)
        : ProKit.ctaOf(context);
    final side = outlined
        ? BorderSide(color: danger ? ProKit.lineOf(context) : fg.withValues(alpha: 0.75), width: 1.5)
        : BorderSide.none;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Material(
        color: onPressed == null ? bg.withValues(alpha: 0.5) : bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: side),
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onPressed,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: fontSize + 6, color: fg),
                  const SizedBox(width: 12),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: fontSize,
                      fontWeight: FontWeight.w700,
                      color: fg,
                      height: 1.2,
                    ),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 10),
                  Icon(trailingIcon, size: fontSize + 6, color: fg),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bold section heading (Manrope) used between cards.
class ProHeading extends StatelessWidget {
  const ProHeading(this.text, {super.key, this.size = 22});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: 'Manrope',
      fontSize: size,
      fontWeight: FontWeight.w800,
      color: ZangarColors.of(context).ink,
      height: 1.2,
    ),
  );
}

/// Field label with the red required asterisk of the references.
class ProFieldLabel extends StatelessWidget {
  const ProFieldLabel(this.text, {super.key, this.required = false, this.size = 17});
  final String text;
  final bool required;
  final double size;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Text.rich(
      TextSpan(
        text: text,
        children: [
          if (required)
            const TextSpan(text: ' *', style: TextStyle(color: ProKit.required)),
        ],
      ),
      style: TextStyle(fontSize: size, color: z.muted, height: 1.2, fontWeight: FontWeight.w400),
    );
  }
}

/// Outlined rounded box that frames an input or a picker value (reference fields, 12dp radius).
class ProFieldBox extends StatelessWidget {
  const ProFieldBox({super.key, required this.child, this.height = 46, this.padding, this.radius = 14, this.fill});
  final Widget child;
  final double height;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final dark = ProKit.dark(context);
    return Container(
      height: height,
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: fill ?? (dark ? ZangarColors.of(context).card : const Color(0xFFFBF9FA)),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: ProKit.fieldLineOf(context), width: 1.2),
      ),
      child: child,
    );
  }
}

/// Plain text input styled as a [ProFieldBox] (no Material underline/outline of its own).
class ProTextInput extends StatelessWidget {
  const ProTextInput({
    super.key,
    required this.controller,
    this.fieldKey,
    this.height = 46,
    this.keyboardType,
    this.suffix,
    this.size = 19,
    this.errorText,
    this.maxLines = 1,
    this.hint,
    this.onChanged,
    this.inputFormatters,
  });
  final TextEditingController controller;
  final Key? fieldKey;
  final double height;
  final TextInputType? keyboardType;
  final Widget? suffix;
  final double size;
  final String? errorText;
  final int maxLines;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProFieldBox(
          height: height,
          padding: EdgeInsets.only(left: 16, right: suffix == null ? 12 : 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: fieldKey,
                  controller: controller,
                  keyboardType: keyboardType,
                  inputFormatters: inputFormatters,
                  onChanged: onChanged,
                  maxLines: maxLines,
                  style: TextStyle(fontSize: size, color: z.ink, height: 1.2),
                  cursorColor: z.primary,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    hintText: hint,
                    hintStyle: TextStyle(fontSize: size, color: z.muted),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              ?suffix,
            ],
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(errorText!, style: TextStyle(fontSize: 13, color: z.danger)),
          ),
      ],
    );
  }
}

/// Scaffold of the pushed references: status-bar inset, header row, scrollable body and an optional
/// pinned bottom action area.
class ProPushScaffold extends StatelessWidget {
  const ProPushScaffold({
    super.key,
    required this.header,
    required this.children,
    this.bottom,
    this.padding = const EdgeInsets.fromLTRB(18, 0, 18, 24),
    this.bottomInset = 18,
  });
  final double bottomInset;
  final Widget header;
  final List<Widget> children;
  final Widget? bottom;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: bottom == null,
        child: Column(
          children: [
            header,
            Expanded(child: ListView(padding: padding, children: children)),
            if (bottom != null)
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(18, 8, 18, bottomInset),
                  child: bottom,
                ),
              ),
          ],
        ),
      ),
    );
  }
}


/// Central back-navigation guard for forms. While [isDirty] is true, the system back button/gesture and
/// the app-bar arrow ask before leaving; a clean form pops normally (keeps the predictive back animation).
/// A programmatic `Navigator.pop(result)` after a successful submit is never blocked.
class ProUnsavedGuard extends StatelessWidget {
  const ProUnsavedGuard({super.key, required this.isDirty, required this.child, this.listenable});
  final bool Function() isDirty;
  final Widget child;

  /// Rebuilds the guard when typed text changes (merge the form's controllers).
  final Listenable? listenable;

  @override
  Widget build(BuildContext context) {
    Widget guard(BuildContext context) => PopScope<Object?>(
      canPop: !isDirty(),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirmDiscard(context);
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: child,
    );
    final l = listenable;
    return l == null ? guard(context) : ListenableBuilder(listenable: l, builder: (c, _) => guard(c));
  }
}

/// «Выйти без сохранения?» dialog: true when the person chooses to leave.
Future<bool> confirmDiscard(BuildContext context) async {
  final s = Strings.of(context);
  final leave = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('discard-dialog'),
      title: Text(s['discardTitle']),
      content: Text(s['discardBody']),
      actions: [
        TextButton(key: const Key('discard-stay'), onPressed: () => Navigator.of(c).pop(false), child: Text(s['discardStay'])),
        TextButton(key: const Key('discard-leave'), onPressed: () => Navigator.of(c).pop(true), child: Text(s['discardLeave'])),
      ],
    ),
  );
  return leave ?? false;
}
