import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../export_csv.dart' if (dart.library.js_interop) '../export_csv_web.dart';
import 'table_strings.dart';

/// Server CSV export. Web downloads the file; the app copies the text (no file-saver is bundled) and says so.
class CsvExportButton extends StatefulWidget {
  const CsvExportButton({super.key, required this.fetch, required this.filename, this.label});
  final Future<String> Function() fetch;
  final String filename;

  /// The frame's own wording, when it is not the plain `Экспорт`.
  final String? label;

  @override
  State<CsvExportButton> createState() => _CsvExportButtonState();
}

class _CsvExportButtonState extends State<CsvExportButton> {
  bool _busy = false;

  Future<void> _run() async {
    final s = TableStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    var message = s['exportFailed'];
    try {
      var text = await widget.fetch();
      // The web saver adds its own BOM, so drop the server's.
      if (text.startsWith('\uFEFF')) text = text.substring(1);
      await exportCsv(text, filename: widget.filename);
      message = s[kIsWeb ? 'exportSaved' : 'exportCopied'];
    } on Object {
      // The failure message is shown below.
    }
    if (mounted) setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label ?? TableStrings.of(context)['export'];
    final onPressed = _busy ? null : _run;
    if (MediaQuery.sizeOf(context).width < 700) {
      return IconButton(tooltip: label, onPressed: onPressed, icon: const Icon(Icons.file_download_outlined));
    }
    return IntrinsicWidth(
      child: OutlinedButton.icon(onPressed: onPressed, icon: const Icon(Icons.file_download_outlined), label: Text(label)),
    );
  }
}
