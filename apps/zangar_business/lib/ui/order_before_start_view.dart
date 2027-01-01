import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'estimates_section.dart';
import 'order_actions_sheet.dart';
import 'order_history_screen.dart';
import 'order_inline_photos.dart';
import 'work_report_controller.dart';
import 'order_presentation.dart';
import 'order_rows.dart';
import 'order_v31.dart';
import 'order_work_screen.dart';
import 'order_problem_photos.dart';
import 'strings.dart';

/// V3.1 order before the work starts: «Без мастера» (BZ-V3-033) and «Назначен» (BZ-V3-034). The map lives behind the
/// address row. Work stages, photos and the estimate, which the mocks do not draw, stay below the master.
class OrderBeforeStartView extends StatelessWidget {
  const OrderBeforeStartView({
    super.key,
    required this.order,
    required this.api,
    required this.busy,
    required this.assignedAt,
    required this.message,
    this.conflict = false,
    required this.callMessage,
    required this.work,
    required this.onCall,
    required this.onSpecialist,
    required this.onCallSpecialist,
    required this.onAssign,
    required this.onReschedule,
    required this.onCancel,
  });

  final Order order;
  final OrdersApi api;
  final bool busy;
  final DateTime? assignedAt;
  final String? message;

  /// The order changed elsewhere and was read again (frame 190).
  final bool conflict;
  final String? callMessage;
  final WorkReportController? work;
  final VoidCallback onCall;

  /// Opens the assigned specialist; null while there is nothing to open.
  final VoidCallback? onSpecialist;
  final VoidCallback? onCallSpecialist;
  final VoidCallback onAssign;
  final VoidCallback onReschedule;
  final VoidCallback onCancel;

  bool get _assigned => order.specialistId != null;

  static String _clock(DateTime at) => '${'${at.hour}'.padLeft(2, '0')}:${'${at.minute}'.padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final access = PartnerAccessScope.of(context);
    final canAssign = access.canDecideOrders && order.canAssign && !busy;
    return Scaffold(
      body: SafeArea(
        bottom: !access.canDecideOrders,
        child: Column(children: [
          ZV31AppBar.back(title: s['incomingHeader'], backLabel: s['back'], onBack: () => Navigator.of(context).maybePop()),
          Expanded(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8), children: [
              if (conflict) Padding(padding: const EdgeInsets.only(bottom: 12), child: BizBanner(key: const Key('order-message'), glyph: ZV31Glyph.alert, title: s['conflictTitle'], body: s['conflictBody'])),
              OrderHeadline(
                order: order,
                when: formatSlotRange(s, order.slot, order.slotMinutes),
                badge: ZStatusBadge(
                  key: const Key('order-status'),
                  kind: _assigned ? kindOf(order.status) : ZStatusKind.pending,
                  label: !_assigned ? s['withoutMaster'] : (order.status == OrderStatus.assigned ? s['pillAssigned'] : statusLabel(s, order.status)),
                ),
              ),
              if (_assigned) OrderProgress(done: 2, label: s['masterAssignedStep']),
              const SizedBox(height: 8),
              if (order.customerName != null) ...[
                OrderCustomerRow(order: order, busy: busy, onCall: onCall, callMessage: callMessage),
                Divider(height: 1, color: z.divider),
              ],
              OrderAddressRow(order: order),
              if (!_assigned) OrderNote(order.note),
              const SizedBox(height: 16),
              Semantics(header: true, child: Text(s['specialist'], style: ZV31Text.subtitle.copyWith(color: z.ink))),
              const SizedBox(height: 4),
              if (_assigned)
                KeyedSubtree(
                  key: const Key('order-specialist'),
                  child: OrderRow(
                    rowKey: const Key('order-specialist-open'),
                    leading: OrderAvatar(order.specialistName ?? ''),
                    title: order.specialistName ?? s['specialist'],
                    subtitle: assignedAt == null ? null : s['assignedAt'].replaceAll('{t}', _clock(assignedAt!)),
                    onTap: onSpecialist,
                    action: onCallSpecialist == null
                        ? null
                        : IconButton(key: const Key('order-call-specialist'), tooltip: s['callCustomer'], onPressed: busy ? null : onCallSpecialist, icon: Icon(Icons.call_outlined, color: z.primary)),
                  ),
                )
              else
                OrderRow(
                  rowKey: const Key('order-no-specialist'),
                  leading: const OrderIconTile(Icons.person_outline),
                  title: s['notAssigned'],
                  subtitle: s['customerWaitsAt'].replaceAll('{t}', _clock(order.slot)),
                  onTap: canAssign ? onAssign : null,
                ),
              if (_assigned) OrderNote(order.note),
              OrderProblemPhotos(key: ValueKey('problem-${order.id}'), api: api, order: order),
              OrderWorkRow(controller: work, writable: false),
              if (_assigned) ...[
                const SizedBox(height: 16),
                OrderInlinePhotos(key: ValueKey('photos-${order.id}'), api: api, order: order),
                const SizedBox(height: 16),
                EstimatesSection(key: ValueKey('estimates-${order.id}-${order.status.name}'), orderId: order.id, api: api, order: order),
              ],
              const SizedBox(height: 8),
              OrderRow(
                rowKey: const Key('history-open'),
                leading: const OrderIconTile(Icons.history),
                title: s['historyTitle'],
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(api: api, order: order))),
              ),
              if (message != null) ...[
                const SizedBox(height: 12),
                Text(message!, key: const Key('order-message'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg)),
              ],
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: access.canDecideOrders ? _actions(context, s) : null,
    );
  }

  Widget _actions(BuildContext context, Strings s) {
    Widget label(String text) => Text(text, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis);
    final secondary = OutlinedButton.styleFrom(foregroundColor: ZV31.of(context).ink, padding: const EdgeInsets.symmetric(horizontal: 8));
    final reschedule = OutlinedButton(key: const Key('action-reschedule'), style: secondary, onPressed: busy || !order.canReschedule ? null : onReschedule, child: label(s['reschedule']));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!_assigned && order.canAssign) ...[
            FilledButton(key: const Key('action-assign'), onPressed: busy ? null : onAssign, child: label(s['assign'])),
            const SizedBox(height: 8),
          ],
          Row(children: [
            Expanded(child: reschedule),
            const SizedBox(width: 8),
            Expanded(
              child: _assigned
                  ? OutlinedButton(key: const Key('action-assign'), style: secondary, onPressed: busy || !order.canAssign ? null : onAssign, child: label(s['changeMaster']))
                  : OutlinedButton(key: const Key('order-menu'), style: secondary, onPressed: busy ? null : () => showOrderActions(context, api: api, order: order, onReschedule: onReschedule, onAssign: onAssign, onCancel: onCancel), child: label(s['more'])),
            ),
          ]),
          if (_assigned && order.canCancel)
            TextButton(key: const Key('action-cancel'), onPressed: busy ? null : onCancel, child: label(s['cancelOrder'])),
        ]),
      ),
    );
  }
}
