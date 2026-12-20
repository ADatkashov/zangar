import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A country the phone field can dial. Kazakhstan is the default.
class PhoneCountry {
  const PhoneCountry(this.iso, this.dial, this.length, this.groups, this.hint);

  final String iso;

  /// Dial code with the "+": "+7".
  final String dial;

  /// National number length without a trunk prefix.
  final int length;

  /// Digit group sizes used for the visual grouping, e.g. [3, 3, 2, 2].
  final List<int> groups;
  final String hint;

  static const kz = PhoneCountry('KZ', '+7', 10, [3, 3, 2, 2], '701 123 45 67');
  static const ru = PhoneCountry('RU', '+7', 10, [3, 3, 2, 2], '912 345 67 89');
  static const kg = PhoneCountry('KG', '+996', 9, [3, 2, 2, 2], '700 12 34 56');
  static const uz = PhoneCountry('UZ', '+998', 9, [2, 3, 2, 2], '90 123 45 67');
  static const all = [kz, ru, kg, uz];

  String get _dialDigits => dial.substring(1);
}

/// Digits of the national number found in whatever was typed or pasted: "+7 (701) 123-45-67", "8 701 123 45 67",
/// "77011234567" and "701 123 45 67" all give "7011234567". Never longer than the country's number.
String nationalDigits(String raw, PhoneCountry country) {
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  final dial = country._dialDigits;
  final plus = raw.trimLeft().startsWith('+');
  if (country.dial == '+7') {
    // Pasted full numbers: "+7…", "7…" or the domestic "8…" with a trunk prefix.
    final trunk = digits.length > country.length && (digits.startsWith('7') || digits.startsWith('8'));
    if (trunk || (plus && digits.startsWith('7'))) {
      digits = digits.substring(1);
    }
  } else if (digits.startsWith(dial) && (plus || digits.length > country.length)) {
    digits = digits.substring(dial.length);
  }
  return digits.length > country.length ? digits.substring(0, country.length) : digits;
}

/// "7011234567" -> "701 123 45 67" (partial input is grouped as far as it goes).
String formatNational(String digits, PhoneCountry country) {
  final parts = <String>[];
  var at = 0;
  for (final size in country.groups) {
    if (at >= digits.length) break;
    final end = at + size < digits.length ? at + size : digits.length;
    parts.add(digits.substring(at, end));
    at = end;
  }
  return parts.join(' ');
}

/// Holds the formatted national number the person sees and the selected country. [e164] is what goes to the server; it is
/// null until the number is complete, so a screen can keep its continue button off until then.
class PhoneFieldController extends TextEditingController {
  PhoneFieldController({this._country = PhoneCountry.kz});

  PhoneCountry _country;

  PhoneCountry get country => _country;

  set country(PhoneCountry value) {
    if (value == _country) return;
    _country = value;
    final digits = nationalDigits(text, value);
    super.value = TextEditingValue(
      text: formatNational(digits, value),
      selection: TextSelection.collapsed(offset: formatNational(digits, value).length),
    );
    notifyListeners();
  }

  String get digits => nationalDigits(text, _country);
  bool get isValid => digits.length == _country.length;

  /// "+77011234567" or null while incomplete.
  String? get e164 => isValid ? '${_country.dial}$digits' : null;

  /// Fills the field from an E.164 number (restoring an earlier entry) or any pasted form.
  void setRaw(String raw) {
    var country = _country;
    final d = raw.replaceAll(RegExp(r'\D'), '');
    if (raw.trimLeft().startsWith('+')) {
      for (final c in PhoneCountry.all) {
        if (d.startsWith(c._dialDigits)) {
          country = c;
          break;
        }
      }
    }
    _country = country;
    final national = nationalDigits(raw, country);
    final shown = formatNational(national, country);
    value = TextEditingValue(text: shown, selection: TextSelection.collapsed(offset: shown.length));
  }
}

/// Keeps the field as the grouped national number: digits only, pasted prefixes dropped, caret kept next to the digit being edited,
/// and deleting a separator removes the digit before it instead of being undone.
class PhoneNumberFormatter extends TextInputFormatter {
  PhoneNumberFormatter(this.country);
  final PhoneCountry Function() country;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final c = country();
    var text = newValue.text;
    var caret = newValue.selection.isValid ? newValue.selection.end : text.length;
    final oldDigits = oldValue.text.replaceAll(RegExp(r'\D'), '');
    final newDigitsRaw = text.replaceAll(RegExp(r'\D'), '');
    // Backspace over a space: same digits, shorter text -> drop the digit in front of the caret.
    if (newValue.text.length < oldValue.text.length && newDigitsRaw == oldDigits && caret > 0) {
      var removeAt = -1;
      var seen = 0;
      for (var i = 0; i < caret && i < text.length; i++) {
        if (RegExp(r'\d').hasMatch(text[i])) {
          removeAt = i;
          seen++;
        }
      }
      if (seen > 0 && removeAt >= 0) {
        text = text.substring(0, removeAt) + text.substring(removeAt + 1);
        caret = removeAt;
      }
    }
    final before = text.substring(0, caret.clamp(0, text.length)).replaceAll(RegExp(r'\D'), '').length;
    final digits = nationalDigits(text, c);
    final shown = formatNational(digits, c);
    final stripped = text.replaceAll(RegExp(r'\D'), '').length - digits.length;
    final atEnd = caret >= text.length || stripped > 0;
    var offset = shown.length;
    if (!atEnd) {
      var counted = 0;
      offset = 0;
      while (offset < shown.length && counted < before) {
        if (RegExp(r'\d').hasMatch(shown[offset])) counted++;
        offset++;
      }
    }
    return TextEditingValue(text: shown, selection: TextSelection.collapsed(offset: offset));
  }
}

/// Small flag drawn in code (no image assets): the four countries the field offers.
class PhoneFlag extends StatelessWidget {
  const PhoneFlag(this.country, {super.key, this.width = 28, this.height = 20});
  final PhoneCountry country;
  final double width, height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: CustomPaint(size: Size(width, height), painter: _FlagPainter(country.iso)),
    ),
  );
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.iso);
  final String iso;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    void band(Color color, double top, double bottom) =>
        canvas.drawRect(Rect.fromLTRB(0, h * top, w, h * bottom), Paint()..color = color);
    switch (iso) {
      case 'RU':
        band(Colors.white, 0, 1 / 3);
        band(const Color(0xFF0039A6), 1 / 3, 2 / 3);
        band(const Color(0xFFD52B1E), 2 / 3, 1);
      case 'UZ':
        band(const Color(0xFF0099B5), 0, .32);
        band(Colors.white, .32, .68);
        band(const Color(0xFF1EB53A), .68, 1);
      case 'KG':
        canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFE8112D));
        canvas.drawCircle(Offset(w / 2, h / 2), h * .26, Paint()..color = const Color(0xFFFFEF00));
      default:
        canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF00AFCA));
        final c = Offset(w / 2, h / 2);
        final sun = Paint()
          ..color = const Color(0xFFFEC50C)
          ..strokeWidth = 1;
        canvas.drawCircle(c, h * .2, sun);
        for (var i = 0; i < 16; i++) {
          final a = i * 3.14159265 / 8;
          canvas.drawLine(c + Offset.fromDirection(a, h * .26), c + Offset.fromDirection(a, h * .36), sun);
        }
    }
  }

  @override
  bool shouldRepaint(_FlagPainter old) => old.iso != iso;
}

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
                boxShadow: style.shadow
                    ? [BoxShadow(color: Colors.black.withValues(alpha: .05), blurRadius: 10, offset: const Offset(0, 3))]
                    : null,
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
                      for (final c in PhoneCountry.all)
                        PopupMenuItem(
                          value: c,
                          child: Row(children: [
                            PhoneFlag(c, width: 24, height: 17),
                            const SizedBox(width: 10),
                            Text('${c.iso}  ${c.dial}'),
                          ]),
                        ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.only(left: 14, right: 8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        PhoneFlag(country, width: style.flagSize.width, height: style.flagSize.height),
                        const SizedBox(width: 10),
                        Text(country.dial, key: const Key('phone-dial'), style: text.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(width: 4),
                        Icon(Icons.keyboard_arrow_down, size: 20, color: chevron),
                      ]),
                    ),
                  ),
                  Container(width: 1.2, height: style.height * .5, color: divider),
                  Expanded(
                    child: TextField(
                      key: fieldKey,
                      controller: controller,
                      enabled: enabled,
                      autofocus: autofocus,
                      style: text,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.telephoneNumberNational],
                      inputFormatters: [PhoneNumberFormatter(() => controller.country)],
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
                ],
              ),
            ),
            if (errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(errorText!, key: const Key('phone-error'), style: TextStyle(color: style.errorBorder ?? scheme.error, fontSize: 13)),
              ),
          ],
        );
      },
    );
  }
}
