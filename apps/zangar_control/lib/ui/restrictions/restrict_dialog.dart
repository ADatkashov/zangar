import 'package:material_ui/material_ui.dart';

import '../../restrictions/restrictions_api.dart';
import '../security_trust/trust_dialog.dart';
import 'restriction_strings.dart';

/// Confirmation of a new restriction: mandatory internal reason, optional explanation for the person and duration.
/// Null when cancelled.
Future<RestrictionTerms?> showRestrictDialog(
  BuildContext context, {
  required String title,
  required String confirm,
  required String body,
}) async {
  final s = RestrictionStrings.of(context);
  var note = '';
  var days = '0';
  final reason = await showTrustDialog(
    context,
    title: title,
    confirm: confirm,
    body: body,
    fields: (refresh) => [
      CodeField(
        key: const Key('restrict-expiry'),
        label: s['expiry'],
        value: days,
        labels: {'0': s['noExpiry'], '1': s['day1'], '7': s['day7'], '30': s['day30'], '90': s['day90']},
        onChanged: (v) => refresh(() => days = v),
      ),
      TextField(
        key: const Key('restrict-note'),
        maxLength: 500,
        minLines: 1,
        maxLines: 3,
        onChanged: (v) => note = v,
        decoration: InputDecoration(labelText: s['partyNote'], helperText: s['partyNoteHint'], helperMaxLines: 3),
      ),
    ],
  );
  if (reason == null) return null;
  return (
    reason: reason,
    partyNote: note.trim().isEmpty ? null : note.trim(),
    expiresAt: days == '0' ? null : DateTime.now().add(Duration(days: int.parse(days))),
  );
}

/// Restricting or lifting a specialist, confirmed either way. Null when cancelled.
Future<RestrictionTerms?> askSpecialistRestriction(
  BuildContext context, {
  required bool restrict,
  required String title,
  required String body,
}) async {
  final s = RestrictionStrings.of(context);
  if (restrict) return showRestrictDialog(context, title: title, confirm: title, body: body);
  final reason = await showTrustDialog(context, title: s['lift'], body: s['liftAsk'], confirm: s['lift']);
  return reason == null ? null : (reason: reason, partyNote: null, expiresAt: null);
}
