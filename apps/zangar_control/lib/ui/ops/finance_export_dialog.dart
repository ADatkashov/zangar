import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../export_csv.dart'
    if (dart.library.js_interop) '../export_csv_web.dart';
import '../localization/loc.dart';
import '../wired/failure.dart';
import 'ops_parts.dart';

/// Server CSV export (slot 066): payments, refunds or accruals for a period. Web downloads the file; the app copies the
/// text (no file-saver is bundled) and says so.
class FinanceExportDialog extends StatefulWidget {
  const FinanceExportDialog({
    super.key,
    required this.api,
    this.initialKind = 'payments',
    this.direct = false,
  });

  /// Direct mode has no partner accruals.
  final bool direct;
  final FinanceApi api;
  final String initialKind;

  @override
  State<FinanceExportDialog> createState() => _FinanceExportDialogState();
}

class _FinanceExportDialogState extends State<FinanceExportDialog> {
  late String _kind = widget.initialKind;
  DateTimeRange? _range;
  bool _busy = false;
  String? _message;

  Future<void> _run() async {
    if (_busy) return;
    final l = Loc.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    String message;
    try {
      final file = await widget.api.export(
        _kind,
        from: _range?.start,
        to: _range?.end,
      );
      // The web saver adds its own BOM, so drop the server's.
      var text = utf8.decode(file.bytes);
      if (text.startsWith('\uFEFF')) text = text.substring(1);
      await exportCsv(text, filename: file.filename);
      message = [
        kIsWeb ? l['op.exportSaved'] : l['op.exportCopied'],
        '${l['op.exportRows']}: ${file.rows}',
        if (file.truncated) l['op.exportCut'],
      ].join('\n');
    } on Object catch (e) {
      message = failureText(l, e);
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _message = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l['op.export']),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l['op.exportKind']),
          Wrap(
            spacing: ZSpace.xs,
            children: [
              for (final (kind, label) in [
                ('payments', l['op.exportPayments']),
                ('refunds', l['op.exportRefunds']),
                if (!widget.direct) ('payouts', l['op.exportPayouts']),
              ])
                ChoiceChip(
                  key: Key('export-$kind'),
                  label: Text(label),
                  selected: _kind == kind,
                  onSelected: _busy
                      ? null
                      : (_) => setState(() => _kind = kind),
                ),
            ],
          ),
          OpsPeriod(
            range: _range,
            onChanged: (v) => setState(() => _range = v),
          ),
          if (_message != null)
            Text(_message!, key: const Key('export-message')),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l['close']),
        ),
        FilledButton(
          key: const Key('export-run'),
          onPressed: _busy ? null : _run,
          child: Text(l['op.exportRun']),
        ),
      ],
    );
  }
}
