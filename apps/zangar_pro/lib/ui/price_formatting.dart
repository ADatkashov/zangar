import 'package:flutter/services.dart';

/// Groups typed digits with spaces while typing («25000» -> «25 000»), keeping
/// the cursor after the same digit count; deleting a separator deletes the
/// digit before it instead of getting stuck. Digits only — the parser also
/// strips whitespace.
class PriceGroupingFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final sel = newValue.selection;
    var digitPos = digits.length;
    if (sel.isValid && sel.start > 0) {
      digitPos = newValue.text
          .substring(0, sel.start)
          .replaceAll(RegExp(r'\D'), '')
          .length;
    }
    final oldDigits = oldValue.text.replaceAll(RegExp(r'\D'), '');
    if (newValue.text.length < oldValue.text.length &&
        digits.length == oldDigits.length &&
        digitPos > 0) {
      digits = digits.substring(0, digitPos - 1) + digits.substring(digitPos);
      digitPos--;
    }
    if (digits.isEmpty) return const TextEditingValue(text: '');
    final grouped = groupThousands(int.tryParse(digits));
    var offset = 0;
    var seen = 0;
    while (offset < grouped.length && seen < digitPos) {
      if (grouped[offset] != ' ') seen++;
      offset++;
    }
    return TextEditingValue(
      text: grouped,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

/// «12 000» for the price field (refs 39/40 show grouped money; the ₸ itself is
/// the field's suffix, so only digits are grouped here). Empty when no value.
String groupThousands(int? value) {
  if (value == null) return '';
  final digits = value.abs().toString();
  final buf = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
    buf.write(digits[i]);
  }
  return buf.toString();
}

