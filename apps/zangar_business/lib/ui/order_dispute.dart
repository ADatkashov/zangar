import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'dispute_detail_screen.dart';
import 'open_dispute_screen.dart';
import 'strings.dart';

/// The dispute of an order in progress (BZ-V3-160/164): the banner while one is open and the bottom-bar entry to it,
/// or to opening one.

/// The open dispute of [disputes]; only an order in progress shows it here.
OrderDispute? openDisputeOf(Order order, List<OrderDispute>? disputes) =>
    order.status != OrderStatus.inProgress ? null : disputes?.where((d) => d.status == DisputeStatus.open).firstOrNull;

class OrderDisputeBanner extends StatelessWidget {
  const OrderDisputeBanner(this.dispute, {super.key});
  final OrderDispute dispute;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final opener = dispute.openedBy;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: MergeSemantics(
        child: Container(
          key: const Key('order-dispute-banner'),
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: z.warningBg, borderRadius: BorderRadius.circular(z.radiusThumb)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s[opener == null ? 'disputeBanner' : 'disputeBanner_$opener'], style: ZV31Text.captionStrong.copyWith(color: z.warningFg)),
              Text(
                s[PartnerAccessScope.of(context).canReplyDisputes ? 'disputeBannerReply' : 'disputeBannerRead'],
                style: ZV31Text.caption.copyWith(color: z.warningFg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «Перейти к спору» while one is open; otherwise «Открыть спор» for a role that may, once the order's disputes are
/// known. [onChanged] reloads the order after either screen.
class OrderDisputeButton extends StatelessWidget {
  const OrderDisputeButton({super.key, required this.order, required this.api, required this.disputes, required this.busy, required this.onChanged});
  final Order order;
  final OrdersApi api;

  /// Null while they are loading.
  final List<OrderDispute>? disputes;
  final bool busy;
  final Future<void> Function() onChanged;

  static bool shownFor(Order order, OrdersApi api, List<OrderDispute>? disputes, PartnerPermissions access) =>
      order.status == OrderStatus.inProgress &&
      disputes != null &&
      (openDisputeOf(order, disputes) != null || access.canOpenDisputes && api is DisputeOpeningApi);

  Future<void> _view(BuildContext context, OrderDispute dispute) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DisputeDetailScreen(
          api: api,
          bookingId: order.id,
          disputeId: dispute.id,
          orderNumber: order.orderNumber,
          serviceTitle: order.serviceTitle,
          reason: dispute.reason,
          description: dispute.description,
          status: dispute.status,
          createdAt: dispute.createdAt,
          openedBy: dispute.openedBy,
        ),
      ),
    );
    await onChanged();
  }

  Future<void> _open(BuildContext context) async {
    final navigator = Navigator.of(context);
    final opened = await navigator.push<OrderDispute>(MaterialPageRoute<OrderDispute>(builder: (_) => OpenDisputeScreen(api: api, disputes: api as DisputeOpeningApi, order: order)));
    await onChanged();
    if (opened != null && context.mounted) await _view(context, opened);
  }

  @override
  Widget build(BuildContext context) {
    if (!shownFor(order, api, disputes, PartnerAccessScope.of(context))) return const SizedBox.shrink();
    final s = Strings.of(context);
    final open = openDisputeOf(order, disputes);
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.sm),
      child: open == null
          ? TextButton(key: const Key('action-dispute-open'), onPressed: busy ? null : () => _open(context), child: Text(s['disputeOpenAction']))
          : TextButton(key: const Key('action-dispute-view'), onPressed: busy ? null : () => _view(context, open), child: Text(s['disputeViewAction'])),
    );
  }
}
