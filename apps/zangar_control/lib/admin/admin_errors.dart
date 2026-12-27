import '../disputes/models.dart';

/// Localization key (see `adminRu`) for an API failure: 403 no permission, 404 operator/client not found,
/// 409 domain conflicts, 400/422 validation; everything else is a generic retryable error.
String adminErrorKey(Object error) {
  if (error is! ControlApiException) return 'er.generic';
  return switch (error.status) {
    403 => 'er.forbidden',
    404 => switch (error.code) {
      'operator_not_found' => 'er.operator_not_found',
      'client_not_found' => 'er.client_not_found',
      _ => 'er.not_found',
    },
    409 => switch (error.code) {
      'operator_exists' ||
      'self_change_forbidden' ||
      'last_super_admin' ||
      'bootstrap_subject' ||
      'operator_subject' => 'er.${error.code}',
      _ => 'er.conflict',
    },
    400 || 422 => 'er.validation',
    _ => 'er.generic',
  };
}
