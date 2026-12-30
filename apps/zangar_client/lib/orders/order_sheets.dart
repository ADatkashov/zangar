import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../booking/models.dart';
import '../booking/scope.dart';
import '../checkout/checkout_common.dart' show dateLabel, networkImage, timeRangeLabel;
import '../service_area.dart';
import '../shell/scope.dart';
import '../shell/support_center.dart';
import '../ui/components.dart' show TimeSlotChip;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatDayShort, formatTime, weekdayShort;
import 'orders_models.dart';
import 'orders_widgets.dart';
import '../ui/on_accent.dart';
/// Result of the manage sheet.
enum ManageChoice { reschedule, cancel }

Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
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
Future<ManageChoice?> showManageSheet(BuildContext context, OrderActions actions) => _sheet<ManageChoice>(context, (context) {
      final s = Strings.of(context);
      final u = context.hpx;
      final c = ZHomeColors.of(context);
      Widget tile(Key k, IconData icon, String label, ManageChoice v, {bool danger = false}) => Semantics(
            button: true,
            label: label,
            excludeSemantics: true,
            child: InkWell(
              key: k,
              onTap: () => Navigator.of(context).pop(v),
              child: Container(
                constraints: BoxConstraints(minHeight: u(120)),
                padding: EdgeInsets.symmetric(horizontal: u(50), vertical: u(20)),
                child: Row(children: [
                  Icon(icon, color: danger ? refDangerSoft : c.accent, size: u(54)),
                  SizedBox(width: u(30)),
                  Expanded(child: Text(label, style: zHomeText(size: u(34), weight: FontWeight.w700, color: danger ? refDangerSoft : c.ink))),
                  Icon(Icons.chevron_right_rounded, color: c.hint, size: u(48)),
                ]),
              ),
            ),
          );
      return SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: EdgeInsets.fromLTRB(u(50), 0, u(50), u(10)), child: Text(s['orManageTitle'], style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.ink))),
          if (actions.reschedule) tile(const Key('manage-reschedule'), Icons.event_repeat_rounded, s['orHReschedule'], ManageChoice.reschedule),
          if (actions.cancel) tile(const Key('manage-cancel'), Icons.cancel_outlined, s['orHCancel'], ManageChoice.cancel, danger: true),
          SizedBox(height: u(20)),
        ]),
      );
    });

/// Structured cancellation categories the partner may see (B5 server taxonomy).
const cancelCategories = ['changed_plans', 'wrong_time_or_address', 'price', 'specialist_request', 'no_longer_needed', 'other'];

/// The categories the cancel reference (15) offers: the first option is preselected there.
const _cancelPageCategories = ['changed_plans', 'specialist_request', 'no_longer_needed', 'other'];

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

/// Cancel the order (ref 15, full page): service card, reason radio list (first
/// preselected), optional comment (server limit 300 — the mock's 500 counter loses to
/// the contract), free-cancel info plate, gradient confirm + lavender back.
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
  String _category = _cancelPageCategories.first;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: _scalePage(
          context,
          (context) {
            final u = context.hpx;
            return Column(
              children: [
                ZCheckoutHeader(title: s['cancelScreenTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                    children: [
                      OrderServiceSummaryCard(order: widget.order),
                      SizedBox(height: u(36)),
                      Text(s['cancelReasonTitle'], style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink)),
                      SizedBox(height: u(20)),
                      Container(
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(u(32)),
                          border: Border.all(color: c.cardBorder, width: 1.2),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < _cancelPageCategories.length; i++) ...[
                              if (i > 0) Divider(height: 1, indent: u(30), endIndent: u(30), color: c.cardBorder),
                              Semantics(
                                button: true,
                                selected: _category == _cancelPageCategories[i],
                                label: s['orCancelCategory_${_cancelPageCategories[i]}'],
                                child: InkWell(
                                  key: Key('cancel-category-${_cancelPageCategories[i]}'),
                                  borderRadius: BorderRadius.circular(u(32)),
                                  onTap: () => setState(() => _category = _cancelPageCategories[i]),
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(28)),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: u(52),
                                          height: u(52),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: _category == _cancelPageCategories[i] ? c.accent : null,
                                            border: Border.all(color: _category == _cancelPageCategories[i] ? c.accent : c.dotIdle, width: 2.5),
                                          ),
                                          child: _category == _cancelPageCategories[i]
                                              ? Center(child: Container(width: u(20), height: u(20), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)))
                                              : null,
                                        ),
                                        SizedBox(width: u(22)),
                                        Expanded(
                                          child: Text(
                                            s['orCancelCategory_${_cancelPageCategories[i]}'],
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: zHomeText(size: u(30), color: c.ink, height: 1.25),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(height: u(36)),
                      Row(
                        children: [
                          Flexible(child: Text(s['cancelCommentTitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink))),
                        ],
                      ),
                      SizedBox(height: u(18)),
                      Container(
                        padding: EdgeInsets.fromLTRB(u(30), u(24), u(30), u(18)),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(u(32)),
                          border: Border.all(color: c.cardBorder, width: 1.2),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              key: const Key('cancel-reason'),
                              controller: _reason,
                              maxLength: _maxReason,
                              maxLines: 4,
                              minLines: 2,
                              textCapitalization: TextCapitalization.sentences,
                              onChanged: (_) => setState(() {}),
                              style: zHomeText(size: u(30), color: c.ink, height: 1.35),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                counterText: '',
                                hintText: s['cancelCommentHint'],
                                hintStyle: zHomeText(size: u(29), color: c.hint, height: 1.35),
                              ),
                            ),
                            SizedBox(height: u(10)),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text('${_reason.text.characters.length} / $_maxReason', key: const Key('cancel-counter'), style: zHomeText(size: u(25), color: c.hint)),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: u(32)),
                      OrderInfoPlate(text: s['cancelFreeNote']),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GradientPill(
                          key: const Key('cancel-confirm'),
                          label: s['cancelOrderCta'],
                          onPressed: () => Navigator.of(context).pop((reason: _reason.text.trim(), category: _category)),
                        ),
                        SizedBox(height: u(20)),
                        LavenderPill(key: const Key('cancel-keep'), label: s['cancelBackToOrder'], onPressed: () => Navigator.of(context).pop()),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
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
  bool _showDays = false;
  bool _showSlots = false;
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
    final c = ZHomeColors.of(context);
    final order = widget.order;
    final now = CityTime.fromInstant(BookingScope.of(context).now());
    final today = DateTime(now.year, now.month, now.day);
    final minutes = order.slotEnd?.difference(order.slot).inMinutes ?? 0;
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: _scalePage(
          context,
          (context) {
            final u = context.hpx;
            final days = [for (var i = 0; i < bookingWindowDays; i++) today.add(Duration(days: i))];
            final free = _slots?.where((t) => t.available && t.start.isAfter(now)).toList();
            return Column(
              children: [
                ZCheckoutHeader(title: s['rescheduleScreenTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                    children: [
                      OrderServiceSummaryCard(order: order),
                      SizedBox(height: u(36)),
                      Container(
                        padding: EdgeInsets.all(u(30)),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(u(32)),
                          border: Border.all(color: c.cardBorder, width: 1.2),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s['rescheduleCurrentTitle'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
                            SizedBox(height: u(22)),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(20)),
                                    decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(u(24))),
                                    child: Row(
                                      children: [
                                        Icon(Icons.calendar_month_outlined, size: u(40), color: c.accent),
                                        SizedBox(width: u(14)),
                                        Flexible(child: Text(dateLabel(s, order.slot, today), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w600, color: c.ink))),
                                      ],
                                    ),
                                  ),
                                ),
                                SizedBox(width: u(18)),
                                Expanded(
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(20)),
                                    decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(u(24))),
                                    child: Row(
                                      children: [
                                        Icon(Icons.schedule_outlined, size: u(40), color: c.accent),
                                        SizedBox(width: u(14)),
                                        Flexible(child: Text(timeRangeLabel(order.slot, minutes), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w600, color: c.ink))),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: u(36)),
                      Container(
                        padding: EdgeInsets.all(u(30)),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(u(32)),
                          border: Border.all(color: c.cardBorder, width: 1.2),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s['orRescheduleTitle'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
                            SizedBox(height: u(22)),
                            _pickerRow(
                              context,
                              icon: Icons.calendar_month_outlined,
                              key: const Key('resched-open-days'),
                              label: '${weekdayShort(s.lang, _day)}, ${formatDayShort(s.lang, _day)}',
                              onTap: () => setState(() {
                                _showDays = !_showDays;
                                _showSlots = false;
                              }),
                            ),
                            if (_showDays) ...[
                              SizedBox(height: u(20)),
                              SizedBox(
                                height: u(130),
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  padding: EdgeInsets.zero,
                                  itemCount: days.length,
                                  separatorBuilder: (_, _) => SizedBox(width: u(14)),
                                  itemBuilder: (context, i) {
                                    final d = days[i];
                                    final sel = d == _day;
                                    return Semantics(
                                      button: true,
                                      selected: sel,
                                      label: '${weekdayShort(s.lang, d)}, ${formatDay(s.lang, d)}',
                                      excludeSemantics: true,
                                      child: GestureDetector(
                                        key: Key('resched-day-$i'),
                                        onTap: () {
                                          setState(() => _day = d);
                                          _load();
                                        },
                                        child: Container(
                                          width: u(120),
                                          decoration: BoxDecoration(color: sel ? c.accent : c.card, border: sel ? null : Border.all(color: c.cardBorder), borderRadius: BorderRadius.circular(u(30))),
                                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                            Text(weekdayShort(s.lang, d), style: zHomeText(size: u(26), color: sel ? onAccent(context) : c.hint)),
                                            Text('${d.day}', style: zHomeText(size: u(40), weight: FontWeight.w800, color: sel ? onAccent(context) : c.ink)),
                                          ]),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                            SizedBox(height: u(18)),
                            _pickerRow(
                              context,
                              icon: Icons.schedule_outlined,
                              key: const Key('resched-open-slots'),
                              label: _picked == null ? s['coPickTime'] : '${formatTime(_picked!)} – ${formatTime(_picked!.add(Duration(minutes: minutes)))}',
                              onTap: () => setState(() {
                                _showSlots = !_showSlots;
                                _showDays = false;
                              }),
                            ),
                            if (_showSlots) ...[
                              SizedBox(height: u(20)),
                              if (_failed)
                                Row(children: [
                                  Expanded(child: Text(s['coSlotsFailed'], style: zHomeText(size: u(28), color: c.hint))),
                                  TextButton(onPressed: _load, child: Text(s['retry'])),
                                ])
                              else if (free == null)
                                const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                              else if (free.isEmpty)
                                Text(s['orRescheduleNone'], key: const Key('resched-none'), style: zHomeText(size: u(28), color: c.hint))
                              else
                                Wrap(spacing: u(14), runSpacing: u(14), children: [
                                  for (final t in free)
                                    SizedBox(
                                      width: u(230),
                                      child: TimeSlotChip(key: Key('resched-slot-${formatTime(t.start)}'), label: formatTime(t.start), selected: _picked == t.start, available: true, busyLabel: s['coSlotBusy'], onTap: () => setState(() => _picked = t.start)),
                                    ),
                                ]),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GradientPill(key: const Key('resched-confirm'), label: s['rescheduleSend'], onPressed: _picked == null ? null : () => Navigator.of(context).pop(_picked)),
                        SizedBox(height: u(20)),
                        LavenderPill(key: const Key('resched-cancel'), label: s['cancel'], onPressed: () => Navigator.of(context).maybePop()),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _pickerRow(BuildContext context, {required IconData icon, required Key key, required String label, required VoidCallback onTap}) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(u(28)),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: u(26), vertical: u(24)),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(u(28)),
            border: Border.all(color: c.cardBorder, width: 1.2),
          ),
          child: Row(
            children: [
              Icon(icon, size: u(44), color: c.accent),
              SizedBox(width: u(18)),
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(30), weight: FontWeight.w600, color: c.ink))),
              Icon(Icons.chevron_right_rounded, size: u(44), color: c.hint),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fallback of "Связаться с мастером" when the order chat is not configured: a support request about this order.
Future<bool> showContactSheet(BuildContext context, OrderCardData order) async {
  final sent = await _sheet<bool>(context, (context) => _ContactSheet(order: order));
  return sent ?? false;
}

class _ContactSheet extends StatefulWidget {
  const _ContactSheet({required this.order});
  final OrderCardData order;
  @override
  State<_ContactSheet> createState() => _ContactSheetState();
}

class _ContactSheetState extends State<_ContactSheet> {
  final _text = TextEditingController();
  bool _sending = false;
  String? _error;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    final body = '${s['orNumber'].replaceAll('{n}', widget.order.orderNumber)}: ${_text.text.trim()}';
    final r = await ShellScope.of(context).support.send(SupportCategory.order, body);
    if (!mounted) return;
    if (r == SupportSend.sent && _text.text.trim().length >= 5) {
      nav.pop(true);
      return;
    }
    setState(() {
      _sending = false;
      _error = r == SupportSend.tooShort || _text.text.trim().length < 5 ? s['orContactTooShort'] : s['orActionFailed'];
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(u(50), 0, u(50), u(30)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['orContactTitle'], style: zHomeText(size: u(42), weight: FontWeight.w800, color: c.ink)),
          SizedBox(height: u(12)),
          Text(s['orContactBody'], key: const Key('contact-body'), style: zHomeText(size: u(30), color: c.hint, height: 1.35)),
          SizedBox(height: u(24)),
          TextField(
            key: const Key('contact-text'),
            controller: _text,
            maxLength: SupportCenter.maxLength - 40,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: zHomeText(size: u(30), color: c.ink),
            decoration: InputDecoration(hintText: s['orContactHint'], hintStyle: zHomeText(size: u(28), color: c.hint), errorText: _error, filled: true, fillColor: c.field, border: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)), borderSide: BorderSide.none)),
          ),
          SizedBox(height: u(20)),
          GradientPill(key: const Key('contact-send'), label: s['orContactSupport'], busy: _sending, onPressed: _send),
        ]),
      ),
    );
  }
}
