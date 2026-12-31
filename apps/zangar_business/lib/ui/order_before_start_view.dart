import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'estimates_section.dart';
import 'order_history_screen.dart';
import 'order_inline_photos.dart';
import 'order_work_blocks.dart';
import 'work_report_controller.dart';
import 'order_presentation.dart';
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
    final price = priceText(s, order);
    final note = order.note?.trim() ?? '';
    final canAssign = access.canDecideOrders && order.canAssign && !busy;
    return Scaffold(
      body: SafeArea(
        bottom: !access.canDecideOrders,
        child: Column(children: [
          ZV31AppBar.back(title: s['incomingHeader'], backLabel: s['back'], onBack: () => Navigator.of(context).maybePop()),
          Expanded(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8), children: [
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
                ZStatusBadge(
                  key: const Key('order-status'),
                  kind: _assigned ? kindOf(order.status) : ZStatusKind.pending,
                  label: !_assigned ? s['withoutMaster'] : (order.status == OrderStatus.assigned ? s['pillAssigned'] : statusLabel(s, order.status)),
                ),
                if (order.orderNumber.isNotEmpty) Text('№${order.orderNumber}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
              const SizedBox(height: 8),
              Text(order.serviceTitle, style: ZV31Text.title.copyWith(color: z.ink)),
              const SizedBox(height: 4),
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
                Text(formatSlotRange(s, order.slot, order.slotMinutes), style: ZV31Text.body.copyWith(color: z.inkMuted)),
                if (price != null) Text(price, key: const Key('order-price'), style: ZV31Text.title.copyWith(color: z.ink)),
              ]),
              if (order.urgent || order.materialsNeeded) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  if (order.urgent) ZStatusBadge(kind: ZStatusKind.danger, label: s['urgentOrder']),
                  if (order.materialsNeeded) ZStatusBadge(kind: ZStatusKind.neutral, label: s['materialsNeeded']),
                ]),
              ],
              if (_assigned) ..._progress(s, z),
              const SizedBox(height: 8),
              if (order.customerName != null) ...[_customerRow(context, s, z, access), Divider(height: 1, color: z.divider)],
              _row(z, key: const Key('order-address'), leading: _tile(z, Icons.location_on_outlined), title: order.street.trim().isEmpty ? s['address'] : orderAddress(s, order), subtitle: s['openOnMapHint'], onTap: _mapAction(context, s, MapAction.show), action: _routeButton(context, s, z)),
              if (!_assigned) ..._comment(s, z, note),
              const SizedBox(height: 16),
              Semantics(header: true, child: Text(s['specialist'], style: ZV31Text.subtitle.copyWith(color: z.ink))),
              const SizedBox(height: 4),
              if (_assigned)
                KeyedSubtree(
                  key: const Key('order-specialist'),
                  child: _row(
                    z,
                    key: const Key('order-specialist-open'),
                    leading: _avatar(z),
                    title: order.specialistName ?? s['specialist'],
                    subtitle: assignedAt == null ? null : s['assignedAt'].replaceAll('{t}', _clock(assignedAt!)),
                    onTap: onSpecialist,
                    action: onCallSpecialist == null
                        ? null
                        : IconButton(key: const Key('order-call-specialist'), tooltip: s['callCustomer'], onPressed: busy ? null : onCallSpecialist, icon: Icon(Icons.call_outlined, color: z.primary)),
                  ),
                )
              else
                _row(
                  z,
                  key: const Key('order-no-specialist'),
                  leading: _tile(z, Icons.person_outline),
                  title: s['notAssigned'],
                  subtitle: s['customerWaitsAt'].replaceAll('{t}', _clock(order.slot)),
                  onTap: canAssign ? onAssign : null,
                ),
              if (_assigned) ..._comment(s, z, note),
              OrderProblemPhotos(key: ValueKey('problem-${order.id}'), api: api, order: order),
              OrderWorkBlock.stages(work, false),
              if (_assigned) ...[
                const SizedBox(height: 16),
                OrderInlinePhotos(key: ValueKey('photos-${order.id}'), api: api, order: order),
                OrderWorkBlock.comment(work, false),
                const SizedBox(height: 16),
                EstimatesSection(key: ValueKey('estimates-${order.id}-${order.status.name}'), orderId: order.id, api: api, order: order),
              ],
              const SizedBox(height: 8),
              _row(
                z,
                key: const Key('history-open'),
                leading: _tile(z, Icons.history),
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

  /// Two of five steps are done once a master is assigned: accepted, assigned, on the way, on site, done.
  List<Widget> _progress(Strings s, ZV31 z) => [
    const SizedBox(height: 16),
    ExcludeSemantics(
      child: Row(children: [
        for (var i = 0; i < 5; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(child: Container(height: 6, decoration: BoxDecoration(color: i < 2 ? z.primary : z.surfaceAlt, borderRadius: BorderRadius.circular(3)))),
        ],
      ]),
    ),
    const SizedBox(height: 8),
    Text(s['masterAssignedStep'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
  ];

  List<Widget> _comment(Strings s, ZV31 z, String note) => [
    if (note.isNotEmpty) ...[
      const SizedBox(height: 8),
      Container(
        key: const Key('order-note'),
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['customerComment'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          const SizedBox(height: 4),
          Text(note, style: ZV31Text.body.copyWith(color: z.ink)),
        ]),
      ),
    ],
  ];

  Widget _customerRow(BuildContext context, Strings s, ZV31 z, PartnerPermissions access) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Semantics(
      // The identifier is a test hook for the DEV capture.
      identifier: access.canWriteJob ? 'order-call-customer' : null,
      child: _row(
        z,
        key: Key(access.canWriteJob ? 'order-call-customer' : 'order-customer-row'),
        leading: _tile(z, Icons.call_outlined),
        title: order.customerName!,
        titleKey: const Key('order-customer'),
        subtitle: access.canWriteJob ? s['customerCallHint'] : s['customer'],
        onTap: access.canWriteJob && !busy ? onCall : null,
      ),
    ),
    if (callMessage != null) Text(callMessage!, key: const Key('order-call-message'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
  ]);

  Widget _tile(ZV31 z, IconData icon) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
    child: Icon(icon, size: 20, color: z.ink),
  );

  Widget _avatar(ZV31 z) {
    final initials = (order.specialistName ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
    return CircleAvatar(radius: 20, backgroundColor: z.primarySoft, child: Text(initials, style: ZV31Text.bodyStrong.copyWith(color: z.onPrimarySoft)));
  }

  /// A row with its own [action] button next to it; the button stays a separate control for screen readers.
  Widget _row(ZV31 z, {required Key key, required Widget leading, required String title, Key? titleKey, String? subtitle, VoidCallback? onTap, Widget? action}) {
    final row = MergeSemantics(
      child: InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, key: titleKey, style: ZV31Text.subtitle.copyWith(color: z.ink)),
              if (subtitle != null) Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ]),
          ),
          if (onTap != null) ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
        ]),
      ),
    ),
    );
    return action == null ? row : Row(children: [Expanded(child: row), action]);
  }

  Widget? _routeButton(BuildContext context, Strings s, ZV31 z) {
    if (MapDestination.tryParse(order.latitude, order.longitude) == null) return null;
    return IconButton(key: const Key('map-route'), tooltip: s['buildRoute'], onPressed: _mapAction(context, s, MapAction.route), icon: Icon(Icons.directions_outlined, color: z.primary));
  }

  /// Null when there is neither a point nor an address: the row then offers nothing.
  VoidCallback? _mapAction(BuildContext context, Strings s, MapAction action) {
    final point = MapDestination.tryParse(order.latitude, order.longitude);
    final address = order.street.trim().isEmpty ? null : orderAddress(s, order);
    if (point == null && address == null) return null;
    return () => openInMaps(context, action: action, destination: point, address: address);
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
                  : OutlinedButton(key: const Key('order-menu'), style: secondary, onPressed: busy ? null : () => _more(context, s), child: label(s['more'])),
            ),
          ]),
          if (_assigned && order.canCancel)
            TextButton(key: const Key('action-cancel'), onPressed: busy ? null : onCancel, child: label(s['cancelOrder'])),
        ]),
      ),
    );
  }

  Future<void> _more(BuildContext context, Strings s) async {
    final cancel = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: TextButton(key: const Key('action-cancel'), onPressed: order.canCancel ? () => Navigator.pop(sheet, true) : null, child: Text(s['cancelOrder'])),
        ),
      ),
    );
    if (cancel == true) onCancel();
  }
}
