import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'strings.dart';
import 'export_csv.dart' if (dart.library.js_interop) 'export_csv_web.dart';

import 'package:flutter/foundation.dart' show kIsWeb;

String _csvField(Object? v) {
  final raw = '${v ?? ''}';
  // Treat untrusted names as spreadsheet text, including after leading spaces.
  final unsafe =
      v is String &&
      (RegExp(r'^[=+@\-＝＋－＠]').hasMatch(raw.trimLeft()) || raw.startsWith('\t') || raw.startsWith('\r') || raw.startsWith('\n'));
  final text = unsafe ? "'$raw" : raw;
  return RegExp(r'[,"\r\n;]').hasMatch(text) ? '"${text.replaceAll('"', '""')}"' : text;
}

/// CSV of the current payments selection (slot 066): generated from the loaded
/// list on-device; the sample cap applies and is stated in the dialog.
Future<void> showPaymentExport(BuildContext context, Strings s, List<ControlPayment> rows) async {
  final header = [
    'intentId',
    'createdAt',
    'orderNumber',
    'service',
    'partner',
    'status',
    'provider',
    'amountTenge',
    'commissionTenge',
    'refundedTenge',
    'currency',
    'mode',
    'method',
  ];
  final csv = StringBuffer(header.join(','));
  for (final p in rows) {
    csv.write('\r\n');
    csv.write(
      [
        p.intentId,
        p.createdAt?.toIso8601String() ?? '',
        p.orderNumber,
        p.serviceTitle,
        p.partnerName,
        p.status,
        p.provider,
        p.amountTenge,
        p.commissionTenge,
        p.refundedTenge,
        p.currency,
        p.mode,
        p.method ?? '',
      ].map(_csvField).join(','),
    );
  }
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(s['finExportTitle']),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${s['finExportNote']} · ${rows.length}', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: ZSpace.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: SingleChildScrollView(
                child: SelectableText(
                  csv.toString(),
                  key: const Key('fin-export-text'),
                  style: const TextStyle(fontSize: 11, fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton.icon(
          key: const Key('fin-export-save'),
          icon: Icon(kIsWeb ? Icons.download_outlined : Icons.copy),
          label: Text(kIsWeb ? s['finExport'] : MaterialLocalizations.of(context).copyButtonLabel),
          onPressed: rows.isEmpty
              ? null
              : () async {
                  final dialog = Navigator.of(context);
                  final route = ModalRoute.of(context);
                  try {
                    await exportCsv(csv.toString());
                    if (context.mounted && route?.isCurrent == true) dialog.pop();
                  } catch (_) {
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirFailed'])));
                  }
                },
        ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close'])),
      ],
    ),
  );
}
