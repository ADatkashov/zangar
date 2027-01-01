import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_v31.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

/// Shared confirmation for the irreversible order actions (BZ-V3-050). Accepting a request has its own sheet.
Future<bool> confirmOrderAction(BuildContext context, OrderAction action) async {
  final s = Strings.of(context);
  final key = action.name;
  final cancel = action == OrderAction.cancel;
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => V31WorkTheme(
      child: Builder(
        builder: (context) => OrderDialog(
          title: s['${key}Title'],
          body: s['${key}Body'],
          actions: [
            FilledButton(
              key: Key('$key-confirm'),
              style: orderDangerStyle(ZV31.of(context)),
              onPressed: () => Navigator.pop(context, true),
              child: Text(s['${key}Confirm'], textAlign: TextAlign.center),
            ),
            const SizedBox(height: 4),
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s[cancel ? 'cancelKeep' : 'back'])),
          ],
        ),
      ),
    ),
  );
  return yes == true;
}
