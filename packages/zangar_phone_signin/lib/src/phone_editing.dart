import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'phone_number.dart';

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
  bool get isValid => digits.length >= _country.minLength && digits.length <= _country.length;

  /// "+77011234567" or null while incomplete.
  String? get e164 => isValid ? '${_country.isInternational ? '+' : _country.dial}$digits' : null;

  /// Fills the field from an E.164 number (restoring an earlier entry) or any pasted form.
  void setRaw(String raw) {
    _country = PhoneCountry.detect(raw, _country);
    final shown = formatNational(nationalDigits(raw, _country), _country);
    value = TextEditingValue(
      text: shown,
      selection: TextSelection.collapsed(offset: shown.length),
    );
  }
}

/// Keeps the field as the grouped national number: digits only, pasted prefixes dropped, caret kept next to the digit being edited,
/// and deleting a separator removes the digit before it instead of being undone.
class PhoneNumberFormatter extends TextInputFormatter {
  PhoneNumberFormatter(this.controller);
  final PhoneFieldController controller;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = newValue.text;
    // A typed "+" or a pasted "+996…" switches to that country (or to the international entry) before any digit is cut.
    final detected = PhoneCountry.detect(text, controller._country);
    if (detected != controller._country) controller._country = detected;
    final c = controller._country;
    // One character at a time is typing; anything bigger is a paste or autofill that may carry a +7 / 8 prefix.
    final typed = (newValue.text.length - oldValue.text.length).abs() <= 1;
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
    final digits = nationalDigits(text, c, paste: !typed);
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
    return TextEditingValue(
      text: shown,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
