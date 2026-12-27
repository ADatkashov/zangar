import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../orders/order_history_screen.dart';
import '../orders/scope.dart';
import '../ui/strings.dart';
import 'checkout_common.dart';
import 'checkout_controller.dart';
import 'scope.dart';

/// Order placed. Shown only after the server created the order; every value comes from its answer.
class OrderPlacedScreen extends StatefulWidget {
  const OrderPlacedScreen({super.key, required this.result});
  final CheckoutResult result;

  @override
  State<OrderPlacedScreen> createState() => _OrderPlacedScreenState();
}

class _OrderPlacedScreenState extends State<OrderPlacedScreen> {
  BookingRequest get _r => widget.result.request;

  /// The server's newer status after a realtime signal; null while the answer of the order placement holds.
  BookingStatus? _status;

  Future<void> _live() async {
    final fresh = await BookingScope.of(context).api.refresh(_r.id);
    if (mounted) setState(() => _status = fresh.status);
  }

  @override
  void initState() {
    super.initState();
    final note = widget.result.addressNote;
    if (note != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)[note])));
      });
    }
  }

  void _home() {
    HomeNavigation.requestHome();
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  /// "Отслеживать заказ": the order's real history (the same screen as in the orders list).
  void _track() {
    OrdersScope.of(context).controller.invalidate();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(orderId: _r.id)));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final r = _r;
    final offer = r.draft.service;
    final status = _status ?? r.status;
    final confirmed = status != BookingStatus.pending && status != BookingStatus.declined && status != BookingStatus.cancelled;
    final started = const {BookingStatus.enRoute, BookingStatus.arrived, BookingStatus.inProgress, BookingStatus.completed}.contains(status);
    final address = [r.draft.street.trim(), if (r.draft.apartment.trim().isNotEmpty) '${s['coApartment']} ${r.draft.apartment.trim()}'].join(', ');
    return RealtimeRefresh(topics: const {RealtimeTopics.order}, bookingId: r.id, onRefresh: _live, child: PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _home();
      },
      child: Scaffold(
        key: const Key('order-placed'),
        backgroundColor: c.page,
        body: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              final u = context.hpx;
              return SafeArea(
                child: Column(children: [
                  Expanded(
                    child: ListView(padding: EdgeInsets.only(bottom: u(30)), children: [
                      Center(child: ZSuccessBadge(size: 380)),
                      Text(s['coCreatedTitle'], key: const Key('placed-title'), textAlign: TextAlign.center, style: zHomeText(size: u(60), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                      SizedBox(height: u(14)),
                      if (r.orderNumber != null)
                        Text(s['coCreatedBody'].replaceAll('{n}', r.orderNumber!), key: const Key('placed-number'), textAlign: TextAlign.center, style: zHomeText(size: u(34), weight: FontWeight.w500, color: c.ink, height: 1.3)),
                      SizedBox(height: u(8)),
                      Padding(padding: EdgeInsets.symmetric(horizontal: u(60)), child: Text(s['coCreatedSub'], textAlign: TextAlign.center, style: zHomeText(size: u(28), color: c.ink, height: 1.35))),
                      SizedBox(height: u(34)),
                      ZOrderResultCard(
                        title: offer.title,
                        price: priceLabel(s, r.priceType ?? offer.priceType, r.priceFromTenge ?? offer.priceFromTenge),
                        when: slotRangeLabel(s, r.draft.slot, offer.slotMinutes),
                        address: address,
                        image: networkImage(r.imageUrl ?? offer.photoUrl),
                      ),
                      SizedBox(height: u(34)),
                      ZNextSteps(title: s['coWhatNext'], steps: [
                        ZNextStep(title: s['coNext1'], subtitle: s['coNext1Sub'], done: true),
                        ZNextStep(title: s['coNext2'], subtitle: confirmed ? s['coNext2Done'] : s['coNext2Pending'], done: confirmed),
                        ZNextStep(title: s['coNext3'], subtitle: s['coNext3Sub'], done: started),
                        ZNextStep(title: s['coNext4'], subtitle: s['coNext4Sub'], done: status == BookingStatus.completed),
                      ]),
                      // Only with a real point: a confirmation screen is not the place to offer copying one's own address.
                      if (MapDestination.tryParse(r.draft.latitude, r.draft.longitude) != null)
                        Padding(
                          padding: EdgeInsets.fromLTRB(u(45), u(34), u(45), 0),
                          child: Center(child: MapActionButtons(latitude: r.draft.latitude, longitude: r.draft.longitude, address: address)),
                        ),
                    ]),
                  ),
                  ZCheckoutBar(
                    label: s['coTrack'],
                    onPressed: _track,
                    secondary: Padding(padding: EdgeInsets.only(top: u(16)), child: ZSoftButton(buttonKey: const Key('placed-home'), label: s['coGoHome'], onPressed: _home)),
                  ),
                ]),
              );
            }),
          );
        }),
      ),
    ));
  }
}
