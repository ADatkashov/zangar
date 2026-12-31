class JobsApiException implements Exception {
  const JobsApiException(this.status, this.code, [this.correlationId]);
  final int status;
  final String code;
  final String? correlationId;

  bool get notLinked => status == 403 && code == 'not_a_specialist';
  bool get deactivated => status == 403 && code == 'specialist_deactivated';

  /// Temporarily restricted by Control (ref 8, ADR-011); support stays available.
  bool get restricted => status == 403 && code == 'account_restricted';
  bool get amountMismatch =>
      status == 422 && code == 'estimate_amount_mismatch';
  bool get invalidSlot => status == 422 && code == 'invalid_slot';
  bool get supportLimit => status == 422 && code == 'support_limit';
  bool get offline => status == 0 && code == 'offline';
  bool get invalidState => status == 409 && code == 'invalid_state';
  bool get estimatePending => status == 409 && code == 'estimate_pending';

  /// A job without a fixed price cannot be completed before the customer approved an estimate.
  bool get estimateRequired => status == 409 && code == 'estimate_required';

  /// The message about the price that stops a completion; null for any other error.
  String? get priceMessageKey => estimatePending
      ? 'pricePending'
      : estimateRequired
      ? 'priceRequired'
      : null;
  bool get notFound => status == 404;
  bool get storageUnavailable => status == 503;
  bool get photoLimit => status == 409 && code == 'photo_limit';
  bool get photoExpired => status == 409 && code == 'photo_expired';
  bool get notUploaded => status == 409 && code == 'not_uploaded';

  @override
  String toString() => 'JobsApiException($status, $code, $correlationId)';
}
