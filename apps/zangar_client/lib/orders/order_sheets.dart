import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../account/account_widgets.dart' show AccountGlyph;
import '../booking/models.dart';
import '../booking/scope.dart';
import '../checkout/checkout_common.dart' show networkImage;
import '../service_area.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatTime, weekdayShort;
import 'order_parts.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';
/// Result of the manage sheet.
enum ManageChoice { reschedule, cancel, support }

Future<T?> showOrderSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: ZHomeColors.of(context).card,
      builder: (context) => ZHomeScale(
        unit: ZHomeScale.unitFor(MediaQuery.sizeOf(context).width),
        child: Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: Builder(builder: builder)),
      ),
    );

/// "Изменить или отменить заказ": only the actions the server allows for the order's current status.
/// The choices open the full-screen pages of refs 14/15 (a sheet only chooses the path).
Future<ManageChoice?> showManageSheet(BuildContext context, OrderActions actions) => showOrderSheet<ManageChoice>(context, (context) {
      final s = Strings.of(context);
      final z = ZV31.of(context);
      Widget row(Key k, IconData icon, String label, ManageChoice v, {String? subtitle}) => ZV31ListRow(
            key: k,
            leading: AccountGlyph(icon: icon, color: z.ink),
            title: label,
            subtitle: subtitle,
            onTap: () => Navigator.of(context).pop(v),
          );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Semantics(header: true, child: Text(s['orManageTitle'], style: ZV31Text.title.copyWith(color: z.ink)))),
              IconButton(key: const Key('manage-close'), tooltip: s['cancel'], onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: z.ink)),
            ]),
            const SizedBox(height: 8),
            if (actions.reschedule) row(const Key('manage-reschedule'), Icons.calendar_today_outlined, s['orHReschedule'], ManageChoice.reschedule),
            if (actions.cancel) row(const Key('manage-cancel'), Icons.close_rounded, s['orHCancel'], ManageChoice.cancel, subtitle: s['cancelFreeNote']),
            row(const Key('manage-support'), Icons.help_outline_rounded, s['orHelpButton'], ManageChoice.support),
          ]),
        ),
      );
    });

/// Structured cancellation categories the partner may see (B5 server taxonomy).
const cancelCategories = ['changed_plans', 'wrong_time_or_address', 'price', 'specialist_request', 'no_longer_needed', 'other'];

/// Service summary card of refs 13/14/15/16: photo, title, order number, status pill.
class OrderServiceSummaryCard extends StatelessWidget {
  const OrderServiceSummaryCard({super.key, required this.order});

  final OrderCardData order;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      padding: EdgeInsets.all(u(28)),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(32)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(u(24)),
            child: SizedBox(
              width: u(140),
              height: u(140),
              child: networkImage(order.imageUrl) ?? ColoredBox(color: c.tile, child: Icon(Icons.image_outlined, size: u(56), color: c.accent)),
            ),
          ),
          SizedBox(width: u(22)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(order.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                SizedBox(height: u(6)),
                Text('№ ${order.orderNumber}', maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint, height: 1.25)),
              ],
            ),
          ),
          SizedBox(width: u(16)),
          Flexible(fit: FlexFit.loose, child: OrderStatusBadge(status: order.status)),
        ],
      ),
    );
  }
}

/// Lavender secondary pill button of refs 14/15 (back to the order / cancel).
class LavenderPill extends StatelessWidget {
  const LavenderPill({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(u(60)),
        onTap: onPressed,
        child: Container(
          constraints: BoxConstraints(minHeight: u(120)),
          padding: EdgeInsets.symmetric(horizontal: u(44), vertical: u(20)),
          decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(u(60))),
          alignment: Alignment.center,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(33), weight: FontWeight.w800, color: c.ink, height: 1.2)),
        ),
      ),
    );
  }
}

/// Lavender info plate of refs 14/15/42: info icon + honest note text.
class OrderInfoPlate extends StatelessWidget {
  const OrderInfoPlate({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(32))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: u(48), color: c.accent),
          SizedBox(width: u(20)),
          Expanded(child: Text(text, style: zHomeText(size: u(28), color: c.ink, height: 1.4))),
        ],
      ),
    );
  }
}

Widget _scalePage(BuildContext context, Widget Function(BuildContext context) body) {
  return LayoutBuilder(builder: (context, box) {
    return ZHomeScale(unit: ZHomeScale.unitFor(box.maxWidth), child: Builder(builder: body));
  });
}

/// Cancel the order (full page): the server's reason categories as pills (first preselected),
/// an optional comment (server limit 300), the free-cancel warning, confirm and keep.
Future<({String reason, String? category})?> showCancelSheet(BuildContext context, {required OrderCardData order}) {
  return Navigator.of(context).push<({String reason, String? category})>(MaterialPageRoute(builder: (_) => CancelOrderScreen(order: order)));
}

class CancelOrderScreen extends StatefulWidget {
  const CancelOrderScreen({super.key, required this.order});

  final OrderCardData order;

  @override
  State<CancelOrderScreen> createState() => _CancelOrderScreenState();
}

class _CancelOrderScreenState extends State<CancelOrderScreen> {
  static const _maxReason = 300; // CancelOrder.reason server limit (OpenAPI) — the PNG counter is 500.

  final _reason = TextEditingController();
  String _category = cancelCategories.first;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Scaffold(
      backgroundColor: z.bg,
      body: SafeArea(
        bottom: false,
        child: _scalePage(
          context,
          (context) => Column(children: [
            ZCheckoutHeader(title: s['cancelScreenTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                OrderHeading(s['cancelReasonTitle'], top: 0),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final category in cancelCategories)
                    OrderPill(key: Key('cancel-category-$category'), label: s['orCancelCategory_$category'], selected: _category == category, onTap: () => setState(() => _category = category)),
                ]),
                const SizedBox(height: 20),
                Text(s['cancelCommentTitle'], style: ZV31Text.label.copyWith(color: z.inkMuted)),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('cancel-reason'),
                  controller: _reason,
                  maxLength: _maxReason,
                  maxLines: 4,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  style: ZV31Text.body.copyWith(color: z.ink),
                  decoration: InputDecoration(counterText: '', hintText: s['cancelCommentHint'], hintStyle: ZV31Text.body.copyWith(color: z.inkMuted)),
                ),
                Align(alignment: AlignmentDirectional.centerEnd, child: Text('${_reason.text.characters.length} / $_maxReason', key: const Key('cancel-counter'), style: ZV31Text.caption.copyWith(color: z.inkMuted))),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: z.warningBg, borderRadius: BorderRadius.circular(z.radiusControl)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.warning_amber_rounded, size: 20, color: z.warningFg),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s['cancelFreeNote'], style: ZV31Text.caption.copyWith(color: z.warningFg))),
                  ]),
                ),
              ]),
            ),
            OrderDock(children: [
              FilledButton(
                key: const Key('cancel-confirm'),
                style: FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg),
                onPressed: () => Navigator.of(context).pop((reason: _reason.text.trim(), category: _category)),
                child: Text(s['cancelOrderCta'], textAlign: TextAlign.center),
              ),
              TextButton(key: const Key('cancel-keep'), onPressed: () => Navigator.of(context).pop(), child: Text(s['cancelBackToOrder'], textAlign: TextAlign.center)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Reschedule the order (ref 14, full page): service card, current slot cells, new
/// date/time picker rows expanding inline (real free slots), send. The reference's
/// reason field and master-confirmation plate have no contract support (the consumer
/// reschedule endpoint moves the slot directly) — recorded absences, not faked.
Future<DateTime?> showRescheduleSheet(BuildContext context, {required OrderCardData order}) {
  return Navigator.of(context).push<DateTime>(MaterialPageRoute(builder: (_) => RescheduleOrderScreen(order: order)));
}

class RescheduleOrderScreen extends StatefulWidget {
  const RescheduleOrderScreen({super.key, required this.order});

  final OrderCardData order;

  @override
  State<RescheduleOrderScreen> createState() => _RescheduleOrderScreenState();
}

class _RescheduleOrderScreenState extends State<RescheduleOrderScreen> {
  late DateTime _day;
  List<TimeSlot>? _slots;
  bool _failed = false;
  DateTime? _picked;
  int _seq = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      final now = CityTime.fromInstant(BookingScope.of(context).now());
      _day = DateTime(now.year, now.month, now.day);
      _load();
    }
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _slots = null;
      _failed = false;
      _picked = null;
    });
    try {
      final slots = await BookingScope.of(context).catalog.slots(widget.order.serviceId, _day);
      if (mounted && seq == _seq) setState(() => _slots = slots);
    } on Object {
      if (mounted && seq == _seq) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final order = widget.order;
    final now = CityTime.fromInstant(BookingScope.of(context).now());
    final today = DateTime(now.year, now.month, now.day);
    final days = [for (var i = 0; i < bookingWindowDays; i++) today.add(Duration(days: i))];
    final free = _slots?.where((t) => t.available && t.start.isAfter(now)).toList();
    return Scaffold(
      backgroundColor: z.bg,
      body: SafeArea(
        bottom: false,
        child: _scalePage(
          context,
          (context) => Column(children: [
            ZCheckoutHeader(title: s['rescheduleScreenTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, runSpacing: 4, children: [
                      Text(s['rescheduleCurrentTitle'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
                      Text(dateTimeText(s, order.slot), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                    ]),
                  ),
                ),
                OrderHeading(s['orRescheduleTitle']),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (var i = 0; i < days.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _DayChip(key: Key('resched-day-$i'), day: days[i], selected: days[i] == _day, onTap: () {
                          setState(() => _day = days[i]);
                          _load();
                        }),
                      ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (_failed)
                  Row(children: [
                    Expanded(child: Text(s['coSlotsFailed'], style: ZV31Text.body.copyWith(color: z.inkMuted))),
                    TextButton(onPressed: _load, child: Text(s['retry'])),
                  ])
                else if (free == null)
                  const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                else if (free.isEmpty)
                  Text(s['orRescheduleNone'], key: const Key('resched-none'), style: ZV31Text.body.copyWith(color: z.inkMuted))
                else
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final t in free)
                      OrderPill(key: Key('resched-slot-${formatTime(t.start)}'), label: formatTime(t.start), selected: _picked == t.start, onTap: () => setState(() => _picked = t.start)),
                  ]),
              ]),
            ),
            OrderDock(children: [
              FilledButton(key: const Key('resched-confirm'), onPressed: _picked == null ? null : () => Navigator.of(context).pop(_picked), child: Text(s['rescheduleSend'], textAlign: TextAlign.center)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({super.key, required this.day, required this.selected, required this.onTap});
  final DateTime day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '${weekdayShort(s.lang, day)}, ${formatDay(s.lang, day)}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? z.primary : null,
            border: Border.all(color: selected ? z.primary : z.controlBorder),
            borderRadius: BorderRadius.circular(z.radiusControl),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(weekdayShort(s.lang, day), style: ZV31Text.caption.copyWith(color: selected ? z.onPrimary : z.inkMuted)),
            Text('${day.day}', style: ZV31Text.section.copyWith(color: selected ? z.onPrimary : z.ink)),
          ]),
        ),
      ),
    );
  }
}
