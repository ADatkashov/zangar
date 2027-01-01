import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../orders/order_history_screen.dart';
import '../orders/scope.dart';
import '../ui/strings.dart';
import 'checkout_controller.dart';
import 'checkout_widgets.dart';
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
    final z = ZV31.of(context);
    final r = _r;
    final status = _status ?? r.status;
    final confirmed = status != BookingStatus.pending && status != BookingStatus.declined && status != BookingStatus.cancelled;
    final started = const {BookingStatus.enRoute, BookingStatus.arrived, BookingStatus.inProgress, BookingStatus.completed}.contains(status);
    final done = status == BookingStatus.completed;
    final address = [r.draft.street.trim(), if (r.draft.apartment.trim().isNotEmpty) '${s['coApartment']} ${r.draft.apartment.trim()}'].join(', ');
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final steps = [
      (s['coNext1'], s['coNext1Sub'], true),
      (s['coNext2'], confirmed ? s['coNext2Done'] : s['coNext2Pending'], confirmed),
      (s['coNext3'], s['coNext3Sub'], started),
      (s['coNext4'], s['coNext4Sub'], done),
    ];
    final current = steps.indexWhere((e) => !e.$3);
    return RealtimeRefresh(topics: const {RealtimeTopics.order}, bookingId: r.id, onRefresh: _live, child: PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _home();
      },
      child: Scaffold(
        key: const Key('order-placed'),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 40, 20, 24), children: [
                Center(child: ExcludeSemantics(child: CircleAvatar(radius: 44, backgroundColor: z.successBg, child: Icon(Icons.check_rounded, size: 40, color: z.successFg)))),
                const SizedBox(height: 16),
                Text(s['coCreatedTitle'], key: const Key('placed-title'), textAlign: TextAlign.center, style: ZV31Text.headline.copyWith(color: z.ink)),
                const SizedBox(height: 12),
                if (r.orderNumber != null) Text(s['coCreatedBody'].replaceAll('{n}', r.orderNumber!), key: const Key('placed-number'), textAlign: TextAlign.center, style: muted),
                Text(s['coCreatedSub'], textAlign: TextAlign.center, style: muted),
                const SizedBox(height: 16),
                CheckoutSection(s['coWhatNext']),
                for (final (i, step) in steps.indexed) _Step(title: step.$1, subtitle: step.$2, done: step.$3, current: i == current),
                // Only with a real point: a confirmation screen is not the place to offer copying one's own address.
                if (MapDestination.tryParse(r.draft.latitude, r.draft.longitude) != null)
                  Padding(padding: const EdgeInsets.only(top: 16), child: Center(child: MapActionButtons(latitude: r.draft.latitude, longitude: r.draft.longitude, address: address))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FilledButton(key: const Key('checkout-next'), onPressed: _track, child: Text(s['coTrack'])),
                const SizedBox(height: 8),
                TextButton(key: const Key('placed-home'), onPressed: _home, child: Text(s['coGoHome'], style: ZV31Text.labelLg.copyWith(color: z.primary))),
              ]),
            ),
          ]),
        ),
      ),
    ));
  }
}

/// One stage of "what happens next": done, current or still ahead.
class _Step extends StatelessWidget {
  const _Step({required this.title, required this.subtitle, required this.done, required this.current});
  final String title;
  final String subtitle;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: Semantics(
        selected: current,
        checked: done,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: done ? z.primary : null, border: done ? null : Border.all(color: current ? z.primary : z.controlBorder, width: 2)),
              child: done
                  ? Icon(Icons.check_rounded, size: 16, color: z.onPrimary)
                  : (current ? Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: z.primary)) : null),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: (current ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(color: done || current ? z.ink : z.inkMuted)),
                Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
