import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'estimate_detail_screen.dart';
import 'order_history_screen.dart';
import 'order_v31.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

enum _Pick { reschedule, assign, estimate, history, cancel }

/// «Действия с заказом» (BZ-V3-038): everything this order still allows, one row each.
Future<void> showOrderActions(
  BuildContext context, {
  required OrdersApi api,
  required Order order,
  required VoidCallback onReschedule,
  required VoidCallback onAssign,
  required VoidCallback onCancel,
}) async {
  // The estimate row exists only when the specialist has proposed one: the company cannot create it.
  OrderEstimate? estimate;
  if (order.specialistId != null) {
    try {
      estimate = (await api.estimates(order.id)).lastOrNull;
    } catch (_) {
      estimate = null;
    }
  }
  if (!context.mounted) return;
  final pick = await showModalBottomSheet<_Pick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => V31WorkTheme(child: _ActionsSheet(order: order, hasEstimate: estimate != null)),
  );
  if (pick == null || !context.mounted) return;
  Future<void> open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  switch (pick) {
    case _Pick.reschedule:
      onReschedule();
    case _Pick.assign:
      onAssign();
    case _Pick.cancel:
      onCancel();
    case _Pick.estimate:
      await open(EstimateDetailScreen(api: api, order: order, estimate: estimate!));
    case _Pick.history:
      await open(OrderHistoryScreen(api: api, order: order));
  }
}

class _ActionsSheet extends StatelessWidget {
  const _ActionsSheet({required this.order, required this.hasEstimate});
  final Order order;
  final bool hasEstimate;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    Widget row(Key key, IconData icon, String title, _Pick pick, {String? subtitle}) => KeyedSubtree(
      key: key,
      child: ZV31ListRow(leading: OrderIconTile(icon), title: title, subtitle: subtitle, onTap: () => Navigator.pop(context, pick)),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Semantics(header: true, child: Text(s['orderActionsTitle'], style: ZV31Text.title.copyWith(color: z.ink)))),
            IconButton(
              tooltip: s['close'],
              onPressed: () => Navigator.pop(context),
              style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, fixedSize: const Size(48, 48)),
              icon: Icon(Icons.close, color: z.ink),
            ),
          ]),
          const SizedBox(height: 8),
          if (order.canReschedule) row(const Key('menu-reschedule'), Icons.calendar_today_outlined, s['rescheduleDateTime'], _Pick.reschedule),
          if (order.canAssign)
            row(const Key('menu-assign'), Icons.refresh, s[order.specialistId == null ? 'assign' : 'changeMaster'], _Pick.assign),
          if (hasEstimate) row(const Key('menu-estimate'), Icons.assignment_outlined, s['estimateRow'], _Pick.estimate),
          row(const Key('menu-history'), Icons.schedule, s['historyTitle'], _Pick.history),
          if (order.canCancel) row(const Key('action-cancel'), Icons.block, s['cancelOrder'], _Pick.cancel, subtitle: s['cancelReasonNeeded']),
        ]),
      ),
    );
  }
}
