part of 'jobs_api.dart';

/// The specialist's side of a direct payment (ADR 019).
abstract class JobPaymentApi {
  /// Amount, method, status and whether this specialist may confirm receipt.
  Future<OrderPayment> payment(String jobId);

  /// The specialist states the money was received (idempotent). 403 `not_collector` without the grant,
  /// 409 `amount_mismatch` when the server's amount differs.
  Future<OrderPayment> confirmPayment(
    String jobId, {
    required int amountTenge,
    required PaymentMethod method,
  });
}

final _paymentClients = Expando<JobPaymentApi>();

/// The payment calls of a host: the real jobs API shares its session; test doubles implement [JobPaymentApi].
JobPaymentApi? jobPaymentsOf(JobsApi api) => switch (api) {
  JobPaymentApi p => p,
  HttpJobsApi h => _paymentClients[h] ??= HttpJobPaymentApi(h),
  _ => null,
};

class HttpJobPaymentApi implements JobPaymentApi {
  HttpJobPaymentApi(this._api);
  final HttpJobsApi _api;

  @override
  Future<OrderPayment> payment(String jobId) async {
    final body = await _api._transport.json(
      () => http.Request(
        'GET',
        Uri.parse('${_api.baseUrl}/api/v1/pro/jobs/$jobId/payment'),
      )..headers['Accept'] = 'application/json',
    );
    return OrderPayment.fromJson(body as Map<String, dynamic>);
  }

  @override
  Future<OrderPayment> confirmPayment(
    String jobId, {
    required int amountTenge,
    required PaymentMethod method,
  }) async {
    final body = await _api._transport.json(
      () =>
          http.Request(
              'POST',
              Uri.parse('${_api.baseUrl}/api/v1/pro/jobs/$jobId/payment/confirm'),
            )
            ..headers['Accept'] = 'application/json'
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({
              'amountTenge': amountTenge,
              'method': method.wire,
            }),
    );
    return OrderPayment.fromJson(body as Map<String, dynamic>);
  }
}

extension PaymentErrors on JobsApiException {
  bool get notCollector => status == 403 && code == 'not_collector';
  bool get selfConfirmation => status == 403 && code == 'self_confirmation';
  bool get paymentAmountMismatch => status == 409 && code == 'amount_mismatch';
  bool get methodUnavailable => code == 'payment_method_unavailable';
}
