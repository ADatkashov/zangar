import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_v31.dart';
import 'reschedule_reasons.dart';
import 'strings.dart';
import 'v31_work_theme.dart';
import '../realtime/live_reload.dart';

/// Full-screen reschedule (BZ-V3-052): a day strip over the server's 14-day horizon, its slot grid and the
/// reason stored on the audit event. Returns slot + reason or null.
Future<RescheduleChoice?> pickSlot(BuildContext context, OrdersApi api, Order order) {
  return Navigator.of(context).push<RescheduleChoice>(
    MaterialPageRoute<RescheduleChoice>(builder: (_) => RescheduleScreen(api: api, order: order)),
  );
}

/// What the screen hands back: the chosen slot wire value and the reason code.
class RescheduleChoice {
  const RescheduleChoice(this.slot, this.reason);
  final String slot;
  final String reason;
}

class RescheduleScreen extends StatefulWidget {
  const RescheduleScreen({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<RescheduleScreen> createState() => _RescheduleScreenState();
}

class _RescheduleScreenState extends State<RescheduleScreen> with LiveReload<RescheduleScreen> {
  late final DateTime _today = CityTime.now();
  late DateTime _day = DateTime(_today.year, _today.month, _today.day);
  List<OrderSlot>? _slots;
  bool _failed = false;
  String? _chosen;
  DateTime? _chosenAt;
  String _reason = rescheduleReasons.first;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.availability};

  /// Re-reads the day's slots; the chosen time stays unless somebody else took it.
  @override
  Future<void> liveReload() async {
    final day = _day;
    if (_slots == null) return;
    final slots = await widget.api.slots(widget.order.serviceId, day);
    if (!mounted || day != _day) return;
    setState(() {
      _slots = slots;
      if (!slots.any((s) => s.start == _chosen && s.available)) {
        _chosen = null;
        _chosenAt = null;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final day = _day;
    setState(() {
      _slots = null;
      _failed = false;
      _chosen = null;
      _chosenAt = null;
    });
    try {
      final r = await widget.api.slots(widget.order.serviceId, day);
      if (mounted && day == _day) {
        setState(() {
          _slots = r;
          // Ref 26 shows a chosen time; preselect the first available slot.
          for (final s in r) {
            if (s.available) {
              _chosen = s.start;
              _chosenAt = s.at;
              break;
            }
          }
        });
      }
    } catch (_) {
      if (mounted && day == _day) setState(() => _failed = true);
    }
  }

  static const _horizon = 14;

  void _pickDay(DateTime day) {
    if (day == _day) return;
    setState(() => _day = day);
    _load();
  }

  Widget _days(Strings s, ZV31 z) {
    final weekdays = switch (s.lang) { 'kk' => weekdaysKk, 'en' => weekdaysEn, _ => weekdaysRu };
    return SingleChildScrollView(
      key: const Key('reschedule-date-row'),
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (var i = 0; i <= _horizon; i++)
          Builder(builder: (context) {
            final day = DateTime(_today.year, _today.month, _today.day + i);
            final selected = day == _day;
            final wd = weekdays[day.weekday - 1];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _Choice(
                key: Key('day-$i'),
                selected: selected,
                width: 56,
                onTap: () => _pickDay(day),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${wd[0].toUpperCase()}${wd.substring(1)}', style: ZV31Text.micro.copyWith(color: selected ? z.onPrimary : z.inkMuted)),
                  Text('${day.day}', style: ZV31Text.section.copyWith(color: selected ? z.onPrimary : z.ink)),
                ]),
              ),
            );
          }),
      ]),
    );
  }

  static String _clock(DateTime at) => '${'${at.hour}'.padLeft(2, '0')}:${'${at.minute}'.padLeft(2, '0')}';

  Widget _slotsPanel(Strings s, ZV31 z) {
    final slots = _slots;
    if (_failed) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s['slotsFailed'], key: const Key('slots-failed'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
        TextButton(onPressed: _load, child: Text(s['retry'])),
      ]);
    }
    if (slots == null) return const ZSkeleton(key: Key('slots-loading'), height: 96);
    if (!slots.any((x) => x.available)) {
      return Text(s['slotsNone'], key: const Key('slots-none'), style: ZV31Text.body.copyWith(color: z.inkMuted));
    }
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final x in slots)
        _Choice(
          key: Key('slot-${x.start}'),
          selected: _chosen == x.start,
          width: 80,
          onTap: x.available
              ? () => setState(() {
                    _chosen = x.start;
                    _chosenAt = x.at;
                  })
              : null,
          child: Text(_clock(x.at), style: ZV31Text.label.copyWith(color: _chosen == x.start ? z.onPrimary : (x.available ? z.ink : z.disabledInk))),
        ),
    ]);
  }

  Future<void> _pickReason() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => V31WorkTheme(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: RescheduleReasonList(selected: _reason, onChanged: (r) => Navigator.pop(sheet, r)),
          ),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _reason = picked);
  }

  String _confirmLabel(Strings s) {
    final at = _chosenAt;
    if (at == null) return s['rescheduleConfirm'];
    final months = switch (s.lang) { 'kk' => monthsKk, 'en' => monthsEn, _ => monthsRu };
    return s['rescheduleTo'].replaceAll('{when}', '${at.day} ${months[at.month - 1]}, ${_clock(at)}');
  }

  /// BZ-V3-052: the current slot, a day strip, the server's free times and the reason.
  @override
  Widget build(BuildContext context) => OrderFlowScaffold(
    backKey: const Key('reschedule-cancel'),
    footer: [
      Builder(
        builder: (context) => FilledButton(
          key: const Key('reschedule-confirm'),
          onPressed: _chosen == null ? null : () => Navigator.pop(context, RescheduleChoice(_chosen!, _reason)),
          child: Text(_confirmLabel(Strings.of(context)), textAlign: TextAlign.center),
        ),
      ),
    ],
    body: Builder(builder: _body),
  );

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final order = widget.order;
    return ListView(
      key: const Key('reschedule-screen'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        Text(
          '${s['rescheduleCurrentLabel']}: ${formatSlotRange(s, order.slot, order.slotMinutes)}',
          key: const Key('reschedule-current'),
          style: ZV31Text.body.copyWith(color: z.inkMuted),
        ),
        OrderHeading(s['rescheduleNewDate']),
        const SizedBox(height: 8),
        _days(s, z),
        OrderHeading(s['rescheduleNewTime'], key: const Key('reschedule-time-row')),
        const SizedBox(height: 8),
        _slotsPanel(s, z),
        const SizedBox(height: 12),
        Text(s['rescheduleReasonTitle'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
        const SizedBox(height: 4),
        OutlinedButton(
          key: const Key('reschedule-reason-field'),
          onPressed: _pickReason,
          style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft, foregroundColor: z.ink, minimumSize: const Size.fromHeight(56)),
          child: Text(s['rescheduleReason_$_reason']),
        ),
        const SizedBox(height: 8),
        Text(s['rescheduleInfoNote'], key: const Key('reschedule-info-note'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}

/// A day or time of the pickers: outlined, filled when chosen, disabled without [onTap].
class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.selected, required this.width, required this.onTap, required this.child});
  final bool selected;
  final double width;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Material(
        color: selected ? z.primary : z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(z.radiusControl),
          side: BorderSide(color: selected ? z.primary : (onTap == null ? z.divider : z.controlBorder)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(z.radiusControl),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: width, minHeight: 48),
            child: Padding(padding: const EdgeInsets.all(8), child: Center(widthFactor: 1, heightFactor: 1, child: child)),
          ),
        ),
      ),
    );
  }
}
