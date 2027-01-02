import 'dart:math' show min;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'strings.dart';
import 'order_v31.dart';
import 'team_v31.dart';
import 'v31_work_theme.dart';

/// Days off on the specialist's profile: the current and future periods, and, for a role that may change
/// the schedule, adding and removing them. Dates only; the server stores no reason.
class TimeOffSection extends StatefulWidget {
  const TimeOffSection({super.key, required this.api, required this.specialistId, required this.canWrite});
  final SpecialistTimeOffApi api;
  final String specialistId;
  final bool canWrite;

  @override
  State<TimeOffSection> createState() => _TimeOffSectionState();
}

class _TimeOffSectionState extends State<TimeOffSection> with LiveReload<TimeOffSection>, AutomaticKeepAliveClientMixin<TimeOffSection> {
  List<DaysOff>? _periods;
  bool _failed = false;
  bool _busy = false;

  /// Key of the last action's outcome; [_error] tells a refusal from a success.
  String? _message;
  bool _error = false;

  @override
  bool get wantKeepAlive => true;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.availability};

  @override
  bool get liveBusy => _busy;

  @override
  Future<void> liveReload() => _load();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final periods = await widget.api.daysOffOf(widget.specialistId);
      if (mounted) {
        setState(() {
          _periods = periods;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = _periods == null);
    }
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    var outcome = done;
    var error = false;
    try {
      await action();
    } catch (e) {
      error = true;
      outcome = _errorKey(e);
    }
    // Read back after a refusal too: a removed or full list is what the refusal is about.
    await _load();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = outcome;
      _error = error;
    });
  }

  static String _errorKey(Object e) => switch (e is OrdersApiException ? e.code : null) {
    'invalid_time_off' => 'daysOffInvalid',
    'too_many_periods' => 'daysOffTooMany',
    'time_off_not_found' => 'daysOffNotFound',
    'insufficient_role' || 'not_a_partner' => 'daysOffNoRole',
    'specialist_not_found' => 'daysOffNoSpecialist',
    _ => 'actionFailed',
  };

  /// The server accepts a period that began up to 31 days ago and ends within two years.
  Future<void> _add() async {
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      currentDate: today,
      firstDate: DateTime(today.year, today.month, today.day - 31),
      lastDate: DateTime(today.year + 2, today.month, min(today.day, DateUtils.getDaysInMonth(today.year + 2, today.month))),
      helpText: Strings.of(context)['daysOffPick'],
    );
    if (picked == null || !mounted) return;
    await _run(() => widget.api.addDaysOff(widget.specialistId, picked.start, picked.end), 'daysOffAdded');
  }

  /// Removing opens the specialist's dates for new orders again, so it is confirmed first (V3.1 «26»).
  Future<void> _remove(DaysOff period) async {
    final s = Strings.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => V31WorkTheme(
        child: Builder(
          builder: (context) => OrderDialog(
            title: s['daysOffRemoveTitle'],
            body: '${_label(s, period)}. ${s['daysOffRemoveBody']}',
            actions: [
              FilledButton(
                key: const Key('time-off-remove-confirm'),
                style: orderDangerStyle(ZV31.of(context)),
                onPressed: () => Navigator.pop(context, true),
                child: Text(s['daysOffRemove']),
              ),
              const SizedBox(height: 4),
              TextButton(key: const Key('time-off-remove-keep'), onPressed: () => Navigator.pop(context, false), child: Text(s['daysOffKeep'])),
            ],
          ),
        ),
      ),
    );
    if (yes == true && mounted) await _run(() => widget.api.removeDaysOff(widget.specialistId, period.id), 'daysOffRemoved');
  }

  static String _label(Strings s, DaysOff p) {
    final months = s.lang == 'kk' ? monthsKk : s.lang == 'en' ? monthsEn : monthsRu;
    String day(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';
    return DateUtils.isSameDay(p.startsOn, p.endsOn) ? day(p.startsOn) : '${day(p.startsOn)} – ${day(p.endsOn)}';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(
      key: const Key('time-off-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(s['daysOffTitle'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
        ),
        const SizedBox(height: 4),
        Text(s['daysOffNote'], key: const Key('time-off-note'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        const SizedBox(height: 8),
        ..._list(s, z),
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(s[_message!], key: const Key('time-off-message'), style: ZV31Text.bodyStrong.copyWith(color: _error ? z.dangerFg : z.ink)),
        ],
        if (widget.canWrite) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('time-off-add'),
            onPressed: _busy || _periods == null ? null : _add,
            child: Text(s['daysOffAdd'], textAlign: TextAlign.center),
          ),
        ],
      ],
    );
  }

  List<Widget> _list(Strings s, ZV31 z) {
    final periods = _periods;
    if (_failed) {
      return [
        Text(s['daysOffLoadFailed'], key: const Key('time-off-failed'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
        TextButton(key: const Key('time-off-retry'), onPressed: _load, child: Text(s['retry'])),
      ];
    }
    if (periods == null) return const [ZSkeleton(key: Key('time-off-loading'), height: 48)];
    if (periods.isEmpty) return [Text(s['daysOffEmpty'], key: const Key('time-off-empty'), style: ZV31Text.body.copyWith(color: z.ink))];
    return [
      for (final (i, period) in periods.indexed) ...[
        if (i > 0) const Divider(height: 1),
        // The button sits under the dates, so long dates and large text never squeeze each other.
        ZV31ListRow(leading: const TeamIconTile(Icons.event_busy_outlined), title: _label(s, period), showChevron: false),
        if (widget.canWrite)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: Key('time-off-remove-${period.id}'),
              onPressed: _busy ? null : () => _remove(period),
              child: Text(s['daysOffRemove']),
            ),
          ),
      ],
    ];
  }
}
