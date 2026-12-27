import 'package:material_ui/material_ui.dart';

import 'strings.dart';

/// Honest help note of the company hub: no chat that does not exist.
Future<void> showSupportDialog(BuildContext context) {
  final s = Strings.of(context);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(s['supportTitle']),
      content: Text(s['supportBody'], key: const Key('support-body')),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close']))],
    ),
  );
}
