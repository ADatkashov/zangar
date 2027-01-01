import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../account/account_widgets.dart' show AccountGlyph;
import '../booking/models.dart';
import '../booking/scope.dart';
import '../checkout/checkout_widgets.dart' show CheckoutAppBar;
import '../service_area.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatTime, weekdayShort;
import 'order_parts.dart';
import 'orders_models.dart';
import 'orders_widgets.dart' show dateTimeText;
/// Result of the manage sheet.
enum ManageChoice { reschedule, cancel, support }

Future<T?> showOrderSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: ZV31.of(context).surface,
      builder: (context) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: Builder(builder: builder)),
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
              ZV31IconButton(key: const Key('manage-close'), glyph: ZV31Glyph.close, style: ZV31IconButtonStyle.tonal, label: s['cancel'], onPressed: () => Navigator.of(context).pop()),
            ]),
            const SizedBox(height: 8),
            if (actions.reschedule) row(const Key('manage-reschedule'), Icons.calendar_today_outlined, s['orHReschedule'], ManageChoice.reschedule),
            if (actions.cancel) row(const Key('manage-cancel'), Icons.close_rounded, s['orHCancel'], ManageChoice.cancel, subtitle: s['cancelFreeShort']),
            row(const Key('manage-support'), Icons.help_outline_rounded, s['orHelpButton'], ManageChoice.support),
          ]),
        ),
      );
    });

/// Structured cancellation categories the partner may see (B5 server taxonomy).
const cancelCategories = ['changed_plans', 'wrong_time_or_address', 'price', 'specialist_request', 'no_longer_needed', 'other'];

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
        top: false,
        bottom: false,
        child: Column(children: [
            CheckoutAppBar(title: s['cancelScreenTitle']),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                OrderHeading(s['cancelReasonTitle'], top: 0),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final category in cancelCategories)
                    OrderPill(key: Key('cancel-category-$category'), label: s['orCancelCategory_$category'], selected: _category == category, onTap: () => setState(() => _category = category)),
                ]),
                const SizedBox(height: 20),
                ZV31Input(
                  label: s['cancelCommentTitle'],
                  fieldKey: const Key('cancel-reason'),
                  controller: _reason,
                  hint: s['cancelCommentHint'],
                  maxLength: _maxReason,
                  maxLines: 4,
                  onChanged: (_) => setState(() {}),
                ),
                Align(alignment: AlignmentDirectional.centerEnd, child: Text('${_reason.text.characters.length} / $_maxReason', key: const Key('cancel-counter'), style: ZV31Text.caption.copyWith(color: z.inkMuted))),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: z.warningBg, borderRadius: BorderRadius.circular(z.radiusControl)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.warning_amber_rounded, size: 20, color: z.warningFg),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s['cancelWarningTitle'], style: ZV31Text.caption.copyWith(color: z.warningFg, fontWeight: FontWeight.w700)),
                        Text('${s['cancelWarningBody']} ${s['cancelFreeNote']}', style: ZV31Text.caption.copyWith(color: z.warningFg)),
                      ]),
                    ),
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
        top: false,
        bottom: false,
        child: Column(children: [
            CheckoutAppBar(title: s['rescheduleScreenTitle']),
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
                        child: ZV31DayChip(key: Key('resched-day-$i'), weekday: weekdayShort(s.lang, days[i]), day: '${days[i].day}', selected: days[i] == _day, onTap: () {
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
                      ZV31TimeSlot(key: Key('resched-slot-${formatTime(t.start)}'), time: formatTime(t.start), selected: _picked == t.start, onTap: () => setState(() => _picked = t.start)),
                  ]),
              ]),
            ),
            OrderDock(children: [
              FilledButton(key: const Key('resched-confirm'), onPressed: _picked == null ? null : () => Navigator.of(context).pop(_picked), child: Text(s['rescheduleSend'], textAlign: TextAlign.center)),
            ]),
          ]),
      ),
    );
  }
}
