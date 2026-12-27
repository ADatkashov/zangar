import 'dart:async';

import 'package:flutter/foundation.dart';

import '../orders/models.dart' show OrdersApiException;
import '../orders/models.dart' show Order;
import '../orders/orders_api.dart' show OrdersApi;
import '../orders/work_report.dart';

/// State of one order's execution report (ref 24): stages and the master comment. Every change goes to the server first and the
/// screen shows the server's answer; [errorKey] is a localisation key for the last failed action, never raw server text.
class WorkReportController extends ChangeNotifier {
  WorkReportController({required this.api, required this.orderId});
  final WorkReportApi api;
  final String orderId;

  /// A loading controller for an assigned order when the API supports the report contract, otherwise null (blocks stay hidden).
  static WorkReportController? forOrder(OrdersApi orders, Order order) {
    final api = WorkReportApi.forOrders(orders);
    return api == null || order.specialistId == null ? null : (WorkReportController(api: api, orderId: order.id)..load());
  }

  WorkReport? report;
  bool loadFailed = false;
  bool busy = false;
  String? errorKey;
  int _seq = 0;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load() async {
    loadFailed = false;
    notifyListeners();
    try {
      final fresh = await api.report(orderId);
      report = fresh;
    } catch (_) {
      loadFailed = report == null;
    }
    notifyListeners();
  }

  Future<bool> addStage(String title) => _run(() => api.addStage(orderId, title, idempotencyKey: 'stage-${DateTime.now().microsecondsSinceEpoch}-${_seq++}'));

  Future<bool> advance(WorkStage stage) {
    final to = stage.status == StageStatus.pending ? StageStatus.inProgress : StageStatus.done;
    return _run(() => api.moveStage(orderId, stage.id, to));
  }

  Future<bool> saveComment(String text) => _run(() => api.setComment(orderId, text.trim()));

  Future<bool> _run(Future<Object?> Function() call) async {
    if (busy) return false; // one request at a time: a double tap must not repeat the action
    busy = true;
    errorKey = null;
    notifyListeners();
    var ok = false;
    try {
      await call();
      ok = true;
    } on OrdersApiException catch (e) {
      errorKey = switch (e.status) {
        403 => 'workNoRights',
        404 || 409 => 'workStale',
        _ => 'actionFailed',
      };
    } catch (_) {
      errorKey = 'actionFailed';
    }
    busy = false;
    notifyListeners();
    // After a conflict the server's current truth replaces what the screen showed.
    await load();
    return ok;
  }

  void clearError() {
    if (errorKey == null) return;
    errorKey = null;
    notifyListeners();
  }
}
