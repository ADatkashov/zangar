/// Turns what a person types into E.164 ("+77011234567"), or null when it cannot be a phone number. Kazakhstan style input is
/// understood ("8 701 123 45 67", "701 123 45 67", "+7 (701) 123-45-67"); any other country must be typed with its "+".
/// This is only a convenience check: the server validates the number again and decides.
String? normalizePhone(String raw) {
  final trimmed = raw.trim();
  final digits = trimmed.replaceAll(RegExp(r'\D'), '');
  String e164;
  if (trimmed.startsWith('+')) {
    e164 = '+$digits';
  } else if (digits.length == 11 && digits.startsWith('8')) {
    e164 = '+7${digits.substring(1)}';
  } else if (digits.length == 11 && digits.startsWith('7')) {
    e164 = '+$digits';
  } else if (digits.length == 10) {
    e164 = '+7$digits';
  } else {
    return null;
  }
  return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(e164) ? e164 : null;
}

/// Phone for display next to the code field: keeps the country code and the last two digits only.
String maskPhone(String e164) {
  if (e164.length < 7) return e164;
  return '${e164.substring(0, 2)} ••• ••• •• ${e164.substring(e164.length - 2)}';
}
