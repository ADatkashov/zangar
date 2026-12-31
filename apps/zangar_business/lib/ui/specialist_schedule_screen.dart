import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_colors.dart';
import 'employee_activity_screen.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Weekly working hours of one specialist. Only the days that are switched on restrict
/// assignment (the server refuses an out-of-hours assignment); with every day off the
/// personal restriction is cleared and only the company schedule and the on-shift switch apply.
class SpecialistScheduleScreen extends StatefulWidget {
  const SpecialistScheduleScreen({super.key, required this.api, required this.specialist});
  final OrdersApi api;
  final Specialist specialist;

  @override
  State<SpecialistScheduleScreen> createState() => _SpecialistScheduleScreenState();
}

class _Row {
  _Row(this.on, this.start, this.end);
  bool on;
  String start;
  String end;
}

class _SpecialistScheduleScreenState extends State<SpecialistScheduleScreen> with LiveReload<SpecialistScheduleScreen> {
  List<_Row>? _rows;
  bool _failed = false;
  bool _busy = false;
  String? _message;
  bool _exceptions = false;

  /// Unsaved edits are never replaced by what another device saved.
  bool _dirty = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.availability};

  @override
  Future<void> liveReload() async {
    if (!_dirty && !_busy && _rows != null) await _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final days = await widget.api.specialistSchedule(widget.specialist.id);
      if (!mounted || _dirty) return;
      setState(() => _rows = [
            for (var d = 1; d <= 7; d++)
              () {
                final w = days.where((x) => x.weekday == d);
                return w.isNotEmpty ? _Row(true, w.first.start, w.first.end) : _Row(false, '09:00', '18:00');
              }(),
          ]);
    } catch (_) {
      if (mounted) setState(() => _failed = _rows == null);
    }
  }

  Future<void> _pick(_Row r, bool start) async {
    final cur = (start ? r.start : r.end).split(':');
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(cur[0]), minute: int.parse(cur[1])), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: w!));
    if (t == null || !mounted) return;
    String p(int n) => n.toString().padLeft(2, '0');
    _dirty = true;
    setState(() => start ? r.start = '${p(t.hour)}:${p(t.minute)}' : r.end = '${p(t.hour)}:${p(t.minute)}');
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    final rows = _rows!;
    for (final r in rows) {
      if (r.on && r.end.compareTo(r.start) <= 0) {
        setState(() => _message = s['scheduleInvalid']);
        return;
      }
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.api.saveSpecialistSchedule(widget.specialist.id, [for (var i = 0; i < 7; i++) if (rows[i].on) WorkDay(weekday: i + 1, start: rows[i].start, end: rows[i].end)]);
      if (mounted) {
        setState(() {
          _busy = false;
          _dirty = false;
          _message = s['scheduleSaved'];
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = s['actionFailed'];
        });
      }
    }
  }

  String get _initials => specialistInitials(widget.specialist.name);

  Future<void> _openActivity() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => EmployeeActivityScreen(api: widget.api, specialist: widget.specialist)),
    );
  }

  /// Ref 51 identity card: initials avatar (no photo field), name, specialty,
  /// mint activity pill; the calendar button opens the busy calendar (ref 53).
  Widget _identityCard(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final specialty = widget.specialist.specialtyFor(s.lang);
    final activeOn = widget.specialist.active && widget.specialist.available;
    return ZCard(
      key: const Key('spec-identity'),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: dark ? BizColors.brandSurfaceDark : BizColors.brandAvatar,
            child: Text(_initials, style: theme.textTheme.titleLarge?.copyWith(color: BizColors.brand, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.specialist.name, key: const Key('spec-identity-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                if (specialty != null) Text(specialty, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                const SizedBox(height: ZSpace.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: activeOn ? BizColors.successSurface : colors.skeleton, borderRadius: BorderRadius.circular(999)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: activeOn ? BizColors.successStrong : colors.muted)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          !widget.specialist.active ? s['inactive'] : widget.specialist.available ? s['employeeActive'] : s['offShift'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: activeOn ? BizColors.success : colors.muted, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          OutlinedButton(
            key: const Key('spec-open-activity'),
            onPressed: _openActivity,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.all(ZSpace.sm),
              foregroundColor: BizColors.brand,
              side: BorderSide(color: colors.outline),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              minimumSize: const Size(48, 48),
            ),
            child: const Icon(Icons.calendar_month_outlined, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _modeBar(Strings s) {
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget segment(bool exceptions, String label, Key key) {
      final selected = _exceptions == exceptions;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Material(
            color: selected ? BizColors.brand : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: key,
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _exceptions = exceptions),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(color: selected ? Colors.white : theme.textTheme.bodyMedium?.color, fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(color: dark ? BizColors.brandPanelDark : BizColors.brandTrack, borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(children: [
          segment(false, s['scheduleWeekTab'], const Key('spec-mode-week')),
          segment(true, s['scheduleExceptionsTab'], const Key('spec-mode-exceptions')),
        ]),
      ),
    );
  }

  Widget _timePill(String time, Key key, VoidCallback onPressed) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: colors.outline.withValues(alpha: 0.7))),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: SizedBox(
          width: 104,
          height: 44,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(time, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(width: 2),
            Icon(Icons.expand_more, size: 18, color: colors.muted),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final rows = _rows;
    final days = switch (s.lang) { 'kk' => weekdaysFullKk, 'en' => weekdaysFullEn, _ => weekdaysFullRu };
    return Scaffold(
      appBar: BizAppBar(title: Text(s['specialistScheduleTitle'])),
      body: _failed
          ? ZErrorState(key: const Key('spec-schedule-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
                  _identityCard(s),
                  const SizedBox(height: ZSpace.md),
                  _modeBar(s),
                  const SizedBox(height: ZSpace.md),
                  if (_exceptions)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                      child: Text(s['scheduleExceptionsUnavailable'], key: const Key('spec-exceptions-note'), style: t.bodyMedium?.copyWith(color: z.muted)),
                    )
                  else ...[
                    ExcludeFocus(excluding: !PartnerAccessScope.of(context).canWriteSchedule, child: IgnorePointer(ignoring: !PartnerAccessScope.of(context).canWriteSchedule, child: ZCard(
                      child: Column(
                        children: [
                          for (var i = 0; i < 7; i++) ...[
                            Padding(
                              key: Key('spec-day-${i + 1}'),
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Checkbox(
                                    key: Key('spec-day-on-${i + 1}'),
                                    value: rows[i].on,
                                    onChanged: (v) => setState(() {
                                      _dirty = true;
                                      rows[i].on = v ?? false;
                                    }),
                                    activeColor: BizColors.brand,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  Expanded(child: Text(days[i], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                                  if (rows[i].on) ...[
                                    _timePill(rows[i].start, Key('spec-day-start-${i + 1}'), () => _pick(rows[i], true)),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: ZSpace.xs),
                                      child: Text('–', style: t.bodyMedium?.copyWith(color: z.muted)),
                                    ),
                                    _timePill(rows[i].end, Key('spec-day-end-${i + 1}'), () => _pick(rows[i], false)),
                                  ] else
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 10),
                                      decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandTrack, borderRadius: BorderRadius.circular(12)),
                                      child: Text(s['dayOff'], style: t.bodyMedium?.copyWith(color: z.muted)),
                                    ),
                                ],
                              ),
                            ),
                            if (i < 6) Divider(height: 1, color: z.outline.withValues(alpha: 0.5)),
                          ],
                        ],
                      ),
                    ))),
                    const SizedBox(height: ZSpace.md),
                    Container(
                      padding: const EdgeInsets.all(ZSpace.md),
                      decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandTrack, borderRadius: BorderRadius.circular(16)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Icon(Icons.calendar_month_outlined, color: BizColors.brand, size: 22),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: Text(s['scheduleInfoBanner'], style: t.bodyMedium)),
                      ]),
                    ),
                    const SizedBox(height: ZSpace.md),
                    if (_message != null) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: Text(_message!, key: const Key('spec-schedule-message'), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
                    if (PartnerAccessScope.of(context).canWriteSchedule) FilledButton(
                      key: const Key('spec-schedule-save'),
                      onPressed: _busy ? null : _save,
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      child: Text(s['saveSchedule']),
                    ),
                  ],
                ]),
    );
  }
}
