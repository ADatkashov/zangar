import 'package:material_ui/material_ui.dart';

import 'phone_editing.dart';
import 'phone_flag.dart';
import 'phone_number.dart';

export 'phone_editing.dart';
export 'phone_flag.dart';
export 'phone_number.dart';

/// Look of [ZangarPhoneField]; each app passes its own colours and radius from its design reference.
class PhoneFieldStyle {
  const PhoneFieldStyle({
    this.fill,
    this.border,
    this.focusBorder,
    this.errorBorder,
    this.radius = 16,
    this.height = 56,
    this.text,
    this.hintText,
    this.dividerColor,
    this.chevronColor,
    this.flagSize = const Size(28, 20),
    this.shadow = false,
  });

  final Color? fill, border, focusBorder, errorBorder, dividerColor, chevronColor;
  final double radius, height;
  final TextStyle? text, hintText;
  final Size flagSize;
  final bool shadow;
}

/// One boxed phone field as in the design references: country (flag, dial code, chevron), divider, grouped national number.
/// Kazakhstan +7 is preselected, the keyboard is numeric, pasted numbers in any common form are cleaned up.
class ZangarPhoneField extends StatelessWidget {
  const ZangarPhoneField({
    super.key,
    required this.controller,
    this.style = const PhoneFieldStyle(),
    this.enabled = true,
    this.autofocus = false,
    this.hint,
    this.errorText,
    this.semanticLabel,
    this.onSubmitted,
    this.onChanged,
    this.fieldKey = const Key('phone-field'),
  });

  final PhoneFieldController controller;
  final PhoneFieldStyle style;
  final bool enabled, autofocus;

  /// Overrides the country's own example number.
  final String? hint;
  final String? errorText;

  /// Spoken name of the number box when no label is drawn above it ("Номер телефона").
  final String? semanticLabel;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onChanged;
  final Key fieldKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = Theme.of(context).textTheme.bodyLarge ?? const TextStyle();
    final text = (style.text ?? base).copyWith(fontSize: style.text?.fontSize ?? 18, fontWeight: style.text?.fontWeight ?? FontWeight.w500);
    final hintStyle = style.hintText ?? text.copyWith(color: scheme.onSurface.withValues(alpha: .38), fontWeight: FontWeight.w400);
    final border = style.border ?? scheme.outlineVariant;
    final divider = style.dividerColor ?? border;
    final chevron = style.chevronColor ?? scheme.onSurface;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final country = controller.country;
        final lineColor = errorText != null ? (style.errorBorder ?? scheme.error) : border;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: style.height,
              decoration: BoxDecoration(
                color: style.fill ?? scheme.surface,
                borderRadius: BorderRadius.circular(style.radius),
                border: Border.all(color: lineColor, width: errorText != null ? 1.5 : 1.2),
                boxShadow: style.shadow ? [BoxShadow(color: Colors.black.withValues(alpha: .05), blurRadius: 10, offset: const Offset(0, 3))] : null,
              ),
              child: Row(
                children: [
                  PopupMenuButton<PhoneCountry>(
                    key: const Key('phone-country'),
                    enabled: enabled,
                    tooltip: '',
                    initialValue: country,
                    onSelected: (c) {
                      controller.country = c;
                      onChanged?.call();
                    },
                    itemBuilder: (_) => [
                      for (final c in [...PhoneCountry.all, PhoneCountry.international])
                        PopupMenuItem(
                          value: c,
                          child: Row(
                            children: [PhoneFlag(c, width: 24, height: 17), const SizedBox(width: 10), Text(c.isInternational ? '+ …' : '${c.iso}  ${c.dial}')],
                          ),
                        ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.only(left: 14, right: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PhoneFlag(country, width: style.flagSize.width, height: style.flagSize.height),
                          const SizedBox(width: 10),
                          Text(
                            country.dial,
                            key: const Key('phone-dial'),
                            style: text.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.keyboard_arrow_down, size: 20, color: chevron),
                        ],
                      ),
                    ),
                  ),
                  Container(width: 1.2, height: style.height * .5, color: divider),
                  Expanded(
                    child: Semantics(
                      label: semanticLabel,
                      child: TextField(
                        key: fieldKey,
                        controller: controller,
                        enabled: enabled,
                        autofocus: autofocus,
                        style: text,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.telephoneNumberNational],
                        inputFormatters: [PhoneNumberFormatter(controller)],
                        onChanged: (_) => onChanged?.call(),
                        onSubmitted: onSubmitted,
                        decoration: InputDecoration(
                          hintText: hint ?? country.hint,
                          hintStyle: hintStyle,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  errorText!,
                  key: const Key('phone-error'),
                  style: TextStyle(color: style.errorBorder ?? scheme.error, fontSize: 13),
                ),
              ),
          ],
        );
      },
    );
  }
}
