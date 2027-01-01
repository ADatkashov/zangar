import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// V3.1 «Позвонить клиенту?» (`127:202880`): asked before the platform opens a call session; true to go on.
Future<bool> confirmClientCall(BuildContext context) async {
  final s = Strings.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => ProV31(
          child: ZV31Dialog(
            key: const Key('client-call-dialog'),
            title: s['callConfirmTitle'],
            body: s['callMockNote'],
            action: s['callAction'],
            back: s['back'],
            onAction: () => Navigator.of(context).pop(true),
            onBack: () => Navigator.of(context).pop(false),
          ),
        ),
      ) ??
      false;
}

/// The answer to a platform call request; the dialog never shows a phone number.
Future<void> showJobCallDialog(BuildContext context, CallSession? session) {
  final s = Strings.of(context);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      key: const Key('job-call-dialog'),
      title: Text(s['callCustomer']),
      content: Text(
        session == null ? s['callFailed'] : '${session.customerName ?? s['customer']}\n${s['callMockNote']}',
        key: const Key('job-call-message'),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close']))],
    ),
  );
}
