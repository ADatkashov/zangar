import 'package:flutter/services.dart';

/// Web downloads a file; elsewhere the text is copied (no file-saver plugin is bundled), and the caller says so.
Future<void> exportCsv(String text, {String filename = 'zangar-control-payments.csv'}) =>
    Clipboard.setData(ClipboardData(text: text));
