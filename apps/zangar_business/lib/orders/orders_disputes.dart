part of 'orders_api.dart';

/// Opening a dispute, apart from [OrdersApi] so that only the hosts that can do it offer it.
abstract interface class DisputeOpeningApi {
  /// The company opens a dispute on its order in progress (DISPUTES_WRITE); 409 `invalid_state` or `dispute_open`.
  Future<OrderDispute> openDispute(String id, {required String reason, required String description});
}

mixin _HttpDisputes implements DisputeOpeningApi {
  http.Request _req(String method, String path);
  Future<Object?> _json(http.BaseRequest Function() build, {Set<int> ok = const {200}});

  @override
  Future<OrderDispute> openDispute(String id, {required String reason, required String description}) async {
    final j = await _json(
      () => _req('POST', '/api/v1/partner/booking-requests/$id/disputes')
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'reason': reason, 'description': description}),
      ok: const {201},
    );
    return _dispute(j as Map<String, dynamic>);
  }
}

OrderDispute _dispute(Map<String, dynamic> j) => OrderDispute(
  id: j['id'] as String? ?? '',
  reason: j['reason'] as String? ?? 'other',
  description: (j['description'] as String?) ?? '',
  status: _disputeStatus(j['status'] as String?),
  resolution: j['resolution'] as String?,
  createdAt: HttpOrdersApi._wall(j['createdAt'] as String),
  resolvedAt: j['resolvedAt'] == null ? null : HttpOrdersApi._wall(j['resolvedAt'] as String),
  openedBy: j['openedBy'] as String?,
);

DisputeStatus _disputeStatus(String? s) => switch (s) {
  'resolved' => DisputeStatus.resolved,
  'rejected' => DisputeStatus.rejected,
  'cancelled' => DisputeStatus.cancelled,
  _ => DisputeStatus.open,
};
