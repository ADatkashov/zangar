import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<void> exportCsv(String text, {String filename = 'zangar-control-payments.csv'}) async {
  final blob = web.Blob(['\uFEFF$text'.toJS].toJS, web.BlobPropertyBag(type: 'text/csv;charset=utf-8'));
  final url = web.URL.createObjectURL(blob);
  try {
    final link = web.HTMLAnchorElement()
      ..href = url
      ..download = filename;
    link.click();
  } finally {
    Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  }
}
