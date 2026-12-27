/// One CSV line. Untrusted text is kept from being read as a spreadsheet formula.
String csvLine(Iterable<Object?> values) => values.map(_field).join(',');

String _field(Object? v) {
  final raw = '${v ?? ''}';
  final unsafe =
      v is String &&
      (RegExp(r'^[=+@\-＝＋－＠]').hasMatch(raw.trimLeft()) || raw.startsWith('\t') || raw.startsWith('\r') || raw.startsWith('\n'));
  final text = unsafe ? "'$raw" : raw;
  return RegExp(r'[,"\r\n;]').hasMatch(text) ? '"${text.replaceAll('"', '""')}"' : text;
}
