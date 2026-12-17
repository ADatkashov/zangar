import 'package:flutter/services.dart';

Future<void> exportCsv(String text) => Clipboard.setData(ClipboardData(text: text));
