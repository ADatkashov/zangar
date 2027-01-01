import 'package:material_ui/material_ui.dart';

import '../orders/models.dart';
import '../orders/order_completion_api.dart';
import '../orders/orders_api.dart';
import 'complete_order_screen.dart';
import 'master_comment_card.dart';
import 'strings.dart';
import 'work_report_controller.dart';
import 'work_stages_card.dart';

/// Ref 24 blocks that exist only when the order has an executor and the work-report API (absent otherwise).
class OrderWorkBlock extends StatelessWidget {
  const OrderWorkBlock.stages(this.controller, this.writable, {super.key}) : comment = false;
  const OrderWorkBlock.comment(this.controller, this.writable, {super.key}) : comment = true;

  final WorkReportController? controller;
  final bool writable;
  final bool comment;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c == null) return const SizedBox.shrink();
    return comment ? MasterCommentCard(controller: c, writable: writable) : WorkStagesCard(controller: c, writable: writable);
  }
}

/// D6: the company's «Завершить заказ» entry. It asks the server which permissions the role holds and stays absent unless
/// the order is in progress and the role may complete (the server remains the authority: 403 is mapped by [guard]).
class OrderCompleteButton extends StatefulWidget {
  const OrderCompleteButton({super.key, required this.api, required this.order, required this.busy, required this.guard, this.label});

  final String? label;

  final OrdersApi api;
  final Order order;
  final bool busy;
  final Future<void> Function(Future<Order> Function()) guard;

  @override
  State<OrderCompleteButton> createState() => _OrderCompleteButtonState();
}

class _OrderCompleteButtonState extends State<OrderCompleteButton> {
  bool _allowed = false;

  @override
  void initState() {
    super.initState();
    completionAllowed(widget.api).then((ok) {
      if (mounted) setState(() => _allowed = ok);
    });
  }

  Future<void> _complete() async {
    final reason = await showCompleteOrderScreen(context, widget.order, widget.api);
    if (reason == null || !mounted) return;
    await widget.guard(() => completeVia(widget.api, widget.order.id, reason));
  }

  @override
  Widget build(BuildContext context) {
    if (!_allowed || widget.order.status != OrderStatus.inProgress) return const SizedBox.shrink();
    return FilledButton(
      key: const Key('action-complete'),
      onPressed: widget.busy ? null : _complete,
      child: Text(widget.busy ? '…' : widget.label ?? Strings.of(context)['completeSubmit']),
    );
  }
}
