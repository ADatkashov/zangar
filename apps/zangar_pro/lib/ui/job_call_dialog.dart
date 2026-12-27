import 'package:material_ui/material_ui.dart';

import '../jobs/models.dart';
import 'strings.dart';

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
