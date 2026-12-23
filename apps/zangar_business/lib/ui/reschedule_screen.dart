import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'order_presentation.dart' show orderAddress, priceText, statusLabel;
import 'reschedule_reasons.dart';
import 'strings.dart';

/// Full-screen reschedule (ref 26): order card with the current slot, a new
/// date row (system date picker over the same 14-day horizon the server
/// grid offers) and a new time row (server slot grid), the notification
/// «Причина переноса» radio cards (stored on the audit event by the API;
/// the mock's preselected «По просьбе клиента» is the default), the
/// notification note and pinned actions. Returns slot + reason or null.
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

class _RescheduleScreenState extends State<RescheduleScreen> {
  late final DateTime _today = DateTime.now();
  late DateTime _day = DateTime(_today.year, _today.month, _today.day);
  List<OrderSlot>? _slots;
  bool _failed = false;
  String? _chosen;
  DateTime? _chosenAt;
  bool _showSlots = false;
  String _reason = rescheduleReasons.first;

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

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(_today.year, _today.month, _today.day),
      lastDate: DateTime(_today.year, _today.month, _today.day + 14),
    );
    if (picked == null || !mounted) return;
    setState(() => _day = DateTime(picked.year, picked.month, picked.day));
    await _load();
  }

  String _dayLabel(String lang, DateTime d) {
    final weekdays = switch (lang) { 'kk' => weekdaysKk, 'en' => weekdaysEn, _ => weekdaysRu };
    final months = switch (lang) { 'kk' => monthsKk, 'en' => monthsEn, _ => monthsRu };
    final wd = weekdays[d.weekday - 1];
    final capitalized = wd.isEmpty ? wd : '${wd[0].toUpperCase()}${wd.substring(1)}';
    return '$capitalized, ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  String _timeRange(DateTime at, int minutes) {
    String p(int n) => n.toString().padLeft(2, '0');
    final end = at.add(Duration(minutes: minutes));
    return '${p(at.hour)}:${p(at.minute)} – ${p(end.hour)}:${p(end.minute)}';
  }

  Widget _orderCard(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = widget.order;
    final price = priceText(s, order);
    final pillText = order.status == OrderStatus.pending
        ? s['declineNewPill']
        : order.status == OrderStatus.confirmed && order.specialistId == null
            ? s['pickAwaitingAssignment']
            : order.status == OrderStatus.assigned || order.status == OrderStatus.accepted || order.status == OrderStatus.enRoute
                ? s['pickInWork']
                : statusLabel(s, order.status);
    return ZCard(
      key: const Key('reschedule-order-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
                child: const Icon(Icons.plumbing_outlined, color: Color(0xFF7025EF), size: 30),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Text(order.serviceTitle, key: const Key('reschedule-service-title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: ZSpace.sm),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (price != null)
                      Text(price, key: const Key('reschedule-price'), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: ZSpace.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: dark ? const Color(0xFF3A2A1A) : const Color(0xFFFDEBD7), borderRadius: BorderRadius.circular(999)),
                      child: Text(pillText, style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFB45309), fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
          const SizedBox(height: ZSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.calendar_month_outlined, color: Color(0xFF7025EF), size: 22),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['rescheduleCurrentLabel'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    Text(formatSlotRange(s, order.slot, order.slotMinutes), key: const Key('reschedule-current'), style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Row(children: [
            const Icon(Icons.location_on_outlined, color: Color(0xFF7025EF), size: 22),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(orderAddress(Strings.of(context), order), style: theme.textTheme.bodyMedium)),
          ]),
        ],
      ),
    );
  }

  Widget _pickerRow(Strings s, {required Key rowKey, required IconData icon, required String label, required String value, required bool hasValue, required VoidCallback onTap}) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.xs),
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: colors.outline.withValues(alpha: 0.6))),
        child: InkWell(
          key: rowKey,
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
                  child: Icon(icon, color: const Color(0xFF7025EF), size: 20),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                Flexible(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: hasValue ? colors.ink : colors.muted),
                  ),
                ),
                const SizedBox(width: ZSpace.xs),
                Icon(Icons.chevron_right, color: colors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _slotsPanel(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final slots = _slots;
    if (_failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['slotsFailed'], key: const Key('slots-failed'), style: t.bodyMedium?.copyWith(color: z.danger)),
          TextButton(onPressed: _load, child: Text(s['retry'])),
        ],
      );
    }
    if (slots == null) return const ZSkeleton(key: Key('slots-loading'), height: 96);
    if (!slots.any((x) => x.available)) {
      return Text(s['slotsNone'], key: const Key('slots-none'), style: t.bodyMedium?.copyWith(color: z.muted));
    }
    return Wrap(
      spacing: ZSpace.xs,
      runSpacing: ZSpace.xs,
      children: [
        for (final x in slots)
          ChoiceChip(
            key: Key('slot-${x.start}'),
            label: Text('${x.at.hour.toString().padLeft(2, '0')}:${x.at.minute.toString().padLeft(2, '0')}'),
            selected: _chosen == x.start,
            onSelected: x.available
                ? (_) => setState(() {
                      _chosen = x.start;
                      _chosenAt = x.at;
                    })
                : null,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = widget.order;
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['rescheduleScreenTitle']),
        subtitle: order.orderNumber.isEmpty ? null : '${s['orderWord']} №${order.orderNumber}',
      ),
      body: ListView(
        key: const Key('reschedule-screen'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
        children: [
          _orderCard(s),
          const SizedBox(height: ZSpace.md),
          Text(s['rescheduleNewDateTime'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          _pickerRow(
            s,
            rowKey: const Key('reschedule-date-row'),
            icon: Icons.calendar_month_outlined,
            label: s['rescheduleNewDate'],
            value: _dayLabel(s.lang, _day),
            hasValue: true,
            onTap: _pickDate,
          ),
          _pickerRow(
            s,
            rowKey: const Key('reschedule-time-row'),
            icon: Icons.schedule_outlined,
            label: s['rescheduleNewTime'],
            value: _chosenAt == null ? s['reschedulePickTime'] : _timeRange(_chosenAt!, order.slotMinutes ?? 60),
            hasValue: _chosenAt != null,
            onTap: () => setState(() => _showSlots = !_showSlots),
          ),
          if (_showSlots) ...[
            const SizedBox(height: ZSpace.xs),
            _slotsPanel(s),
            const SizedBox(height: ZSpace.sm),
          ],
          Text(s['rescheduleReasonTitle'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          RescheduleReasonList(selected: _reason, onChanged: (r) => setState(() => _reason = r)),
          const SizedBox(height: ZSpace.xs),
          Container(
            key: const Key('reschedule-info-note'),
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
            decoration: BoxDecoration(color: dark ? const Color(0xFF1E2A3D) : const Color(0xFFEDF2F9), borderRadius: BorderRadius.circular(16)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline, color: Color(0xFF2F6FED), size: 22),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(s['rescheduleInfoNote'], style: theme.textTheme.bodyMedium)),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('reschedule-confirm'),
                onPressed: _chosen == null ? null : () => Navigator.pop(context, RescheduleChoice(_chosen!, _reason)),
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                child: Text(s['rescheduleConfirm']),
              ),
              const SizedBox(height: ZSpace.sm),
              OutlinedButton(
                key: const Key('reschedule-cancel'),
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                  foregroundColor: const Color(0xFF7025EF),
                  side: const BorderSide(color: Color(0xFF7025EF)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(s['cancel']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
