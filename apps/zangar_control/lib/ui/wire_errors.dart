import 'package:material_ui/material_ui.dart';

import '../admin/admin_errors.dart';
import '../disputes/models.dart';
import 'localization/admin_strings.dart';
import 'localization/wire_strings.dart';

/// Localized message of a failed action: the domain codes of the specialist, review and order endpoints first, then the generic
/// mapping (403 no permission, 404, 409, 400/422, anything else retryable).
String wireErrorText(BuildContext context, Object error) {
  final w = WireStrings.of(context);
  if (error is ControlApiException) {
    final key = switch (error.code) {
      'has_open_jobs' => 'er.has_open_jobs',
      'request_decided' => 'er.request_decided',
      'complaint_decided' => 'er.complaint_decided',
      'reason_required' => 'er.reason_required',
      'resolution_required' => 'er.resolution_required',
      'hide_needs_resolution' => 'er.hide_needs_resolution',
      'partner_mismatch' => 'er.partner_mismatch',
      'specialist_not_found' => 'er.specialist_not_found',
      'request_not_found' => 'er.request_not_found',
      'complaint_not_found' => 'er.complaint_not_found',
      'review_not_found' => 'er.review_not_found',
      _ => null,
    };
    if (key != null) return w[key];
  }
  return AdminStrings.of(context)[adminErrorKey(error)];
}
