import 'package:material_ui/material_ui.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_problem_photos.dart';
import 'order_rows.dart';
import 'order_v31.dart';
import 'order_work_blocks.dart';
import 'strings.dart';
import 'work_report_controller.dart';

/// «Этапы и комментарий мастера» (BZ-V3-035): one row that opens the execution report. Absent while there is nothing
/// to read and nothing this person may write.
class OrderWorkRow extends StatelessWidget {
  const OrderWorkRow({super.key, required this.controller, required this.writable});
  final WorkReportController? controller;

  /// The order is in a state where the report may change; the role is checked on the page.
  final bool writable;

  @override
  Widget build(BuildContext context) {
    final work = controller;
    if (work == null) return const SizedBox.shrink();
    final canWrite = writable && PartnerAccessScope.of(context).canWriteJob;
    return ListenableBuilder(
      listenable: work,
      builder: (context, _) {
        final report = work.report;
        final empty = report == null || (report.stages.isEmpty && report.note == null);
        if (empty && !canWrite && !work.loadFailed) return const SizedBox.shrink();
        return OrderRow(
          rowKey: const Key('order-work-open'),
          leading: const OrderIconTile(Icons.schedule_outlined),
          title: Strings.of(context)['workRow'],
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _OrderWorkScreen(work, canWrite))),
        );
      },
    );
  }
}

class _OrderWorkScreen extends StatelessWidget {
  const _OrderWorkScreen(this.work, this.writable);
  final WorkReportController work;
  final bool writable;

  @override
  Widget build(BuildContext context) => OrderFlowScaffold(
    body: ListView(
      key: const Key('order-work-screen'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [OrderWorkBlock.stages(work, writable), OrderWorkBlock.comment(work, writable)],
    ),
  );
}

/// The customer's comment and problem photos of an order under way. BZ-V3-035 draws neither, so one row keeps them
/// reachable; absent when the customer left nothing.
class OrderClientRequestRow extends StatelessWidget {
  const OrderClientRequestRow({super.key, required this.order, required this.api});
  final Order order;
  final OrdersApi api;

  @override
  Widget build(BuildContext context) {
    if ((order.note?.trim() ?? '').isEmpty && order.problemPhotoCount == 0) return const SizedBox.shrink();
    return OrderRow(
      rowKey: const Key('order-client-request'),
      leading: const OrderIconTile(Icons.chat_bubble_outline),
      title: Strings.of(context)['clientRequestRow'],
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OrderFlowScaffold(
            body: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [OrderNote(order.note), OrderProblemPhotos(api: api, order: order, plain: true)],
            ),
          ),
        ),
      ),
    );
  }
}
