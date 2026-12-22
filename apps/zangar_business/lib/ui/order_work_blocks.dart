import 'package:material_ui/material_ui.dart';

import 'master_comment_card.dart';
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

/// D6: the company's «Завершить заказ» entry; absent unless the order is in progress and the role holds the permission.
class OrderCompleteButton extends StatelessWidget {
  const OrderCompleteButton({super.key, required this.visible, required this.busy, required this.label, required this.onPressed});

  final bool visible;
  final bool busy;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return FilledButton(key: const Key('action-complete'), onPressed: busy ? null : onPressed, child: Text(busy ? '…' : label));
  }
}
