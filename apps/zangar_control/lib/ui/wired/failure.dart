import '../../disputes/models.dart' show ControlApiException;
import '../localization/loc.dart';

/// Operator-facing text for a failed call. Unknown failures fall back to the generic message; the correlation id is
/// appended so support can find the request (it is not a secret).
String failureText(Loc l, Object error) {
  if (error is! ControlApiException) return l['dirActionFailed'];
  final specific = switch (error.code) {
    'invalid_city' ||
    'invalid_category' ||
    'partner_not_found' ||
    'schedule_locked' ||
    'zone_exists' ||
    'invalid_polygon' ||
    'categories_required' ||
    'invalid_district' => 'we.${error.code}',
    _ => null,
  };
  final base = specific != null
      ? l[specific]
      : switch (error.status) {
          403 => l['we.forbidden'],
          404 => l['we.not_found'],
          400 || 422 => l['we.validation'],
          409 => l['we.conflict'],
          _ => l['dirActionFailed'],
        };
  final cid = error.correlationId;
  return cid == null || cid.isEmpty ? base : '$base ($cid)';
}
