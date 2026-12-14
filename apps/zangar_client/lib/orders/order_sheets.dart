import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../shell/scope.dart';
import '../shell/support_center.dart';
import '../ui/components.dart' show TimeSlotChip;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatTime, weekdayShort;
import 'orders_models.dart';
import 'orders_widgets.dart';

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
                  Icon(icon, color: danger ? const Color(0xFFD93A3A) : c.accent, size: u(54)),
                  SizedBox(width: u(30)),
                  Expanded(child: Text(label, style: zHomeText(size: u(34), weight: FontWeight.w700, color: danger ? const Color(0xFFD93A3A) : c.ink))),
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

/// Asks for an optional category + reason and confirms. Returns null when the user keeps the order.
Future<({String reason, String? category})?> showCancelSheet(BuildContext context) =>
    _sheet<({String reason, String? category})>(context, (context) => const _CancelSheet());

class _CancelSheet extends StatefulWidget {
  const _CancelSheet();
  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  final _reason = TextEditingController();
  String? _category;
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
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
          Text(s['orCancelTitle'], style: zHomeText(size: u(42), weight: FontWeight.w800, color: c.ink)),
          SizedBox(height: u(12)),
          Text(s['orCancelBody'], style: zHomeText(size: u(30), color: c.hint, height: 1.35)),
          SizedBox(height: u(26)),
          Text(s['orCancelReason'], style: zHomeText(size: u(28), weight: FontWeight.w700, color: c.ink)),
          SizedBox(height: u(10)),
          Wrap(spacing: u(12), runSpacing: u(12), children: [
            for (final code in cancelCategories)
              ChoiceChip(
                key: Key('cancel-category-$code'),
                label: Text(s['orCancelCategory_$code'], style: zHomeText(size: u(26), color: c.ink)),
                selected: _category == code,
                onSelected: (v) => setState(() => _category = v ? code : null),
              ),
          ]),
          SizedBox(height: u(16)),
          TextField(
            key: const Key('cancel-reason'),
            controller: _reason,
            maxLength: 300,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            style: zHomeText(size: u(30), color: c.ink),
            decoration: InputDecoration(hintText: s['orCancelReasonHint'], hintStyle: zHomeText(size: u(28), color: c.hint), filled: true, fillColor: c.field, border: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)), borderSide: BorderSide.none)),
          ),
          SizedBox(height: u(20)),
          GradientPill(key: const Key('cancel-keep'), label: s['orCancelKeep'], onPressed: () => Navigator.of(context).pop()),
          SizedBox(height: u(18)),
          Center(
            child: TextButton(
              key: const Key('cancel-confirm'),
              onPressed: () => Navigator.of(context).pop((reason: _reason.text.trim(), category: _category)),
              child: Text(s['orCancelConfirm'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: const Color(0xFFD93A3A))),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Picks a new slot from the service's real free slots. Returns the slot the user confirmed, or null.
Future<DateTime?> showRescheduleSheet(BuildContext context, {required String serviceId, required DateTime current}) =>
    _sheet<DateTime>(context, (context) => _RescheduleSheet(serviceId: serviceId, current: current));

class _RescheduleSheet extends StatefulWidget {
  const _RescheduleSheet({required this.serviceId, required this.current});
  final String serviceId;
  final DateTime current;
  @override
  State<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<_RescheduleSheet> {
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
      final now = BookingScope.of(context).now();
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
      final slots = await BookingScope.of(context).catalog.slots(widget.serviceId, _day);
      if (mounted && seq == _seq) setState(() => _slots = slots);
    } on Object {
      if (mounted && seq == _seq) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final now = BookingScope.of(context).now();
    final today = DateTime(now.year, now.month, now.day);
    final days = [for (var i = 0; i < 14; i++) today.add(Duration(days: i))];
    final free = _slots?.where((t) => t.available && t.start.isAfter(now)).toList();
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: EdgeInsets.fromLTRB(u(50), 0, u(50), u(16)), child: Text(s['orRescheduleTitle'], style: zHomeText(size: u(42), weight: FontWeight.w800, color: c.ink))),
        SizedBox(
          height: u(150),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: u(50)),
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
                      Text(weekdayShort(s.lang, d), style: zHomeText(size: u(26), color: sel ? Colors.white : c.hint)),
                      Text('${d.day}', style: zHomeText(size: u(40), weight: FontWeight.w800, color: sel ? Colors.white : c.ink)),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
        SizedBox(height: u(24)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: u(50)),
          child: _failed
              ? Row(children: [Expanded(child: Text(s['coSlotsFailed'], style: zHomeText(size: u(28), color: c.hint))), TextButton(onPressed: _load, child: Text(s['retry']))])
              : free == null
                  ? const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                  : free.isEmpty
                      ? Text(s['orRescheduleNone'], key: const Key('resched-none'), style: zHomeText(size: u(28), color: c.hint))
                      : Wrap(spacing: u(14), runSpacing: u(14), children: [
                          for (final t in free)
                            SizedBox(
                              width: u(230),
                              child: TimeSlotChip(key: Key('resched-slot-${formatTime(t.start)}'), label: formatTime(t.start), selected: _picked == t.start, available: true, busyLabel: s['coSlotBusy'], onTap: () => setState(() => _picked = t.start)),
                            ),
                        ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(u(50), u(30), u(50), u(30)),
          child: GradientPill(key: const Key('resched-confirm'), label: s['orRescheduleConfirm'], onPressed: _picked == null ? null : () => Navigator.of(context).pop(_picked)),
        ),
      ]),
    );
  }
}

/// "Связаться с мастером": the app has no phone or chat with the master, so the honest path is a support request about this order.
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
