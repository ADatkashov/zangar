import 'package:material_ui/material_ui.dart';

import 'strings.dart';

/// Asks before an action that takes something away; false when dismissed.
Future<bool> confirmAction(BuildContext context, {required String question, required String detail, required String action}) async {
  final s = Strings.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(question),
      content: Text(detail),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s['cancel'])),
        FilledButton(key: const Key('action-confirm'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(action)),
      ],
    ),
  );
  return ok ?? false;
}
