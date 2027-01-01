import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'load_error_state.dart';
import 'plural.dart';
import 'schedule_widgets.dart';
import 'strings.dart';
import 'time_off_add_screen.dart';
import 'time_off_widgets.dart';

Future<void> openTimeOffScreen(BuildContext context, {required JobsApi api}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TimeOffScreen(api: api)));

/// V3.1 «Выходные дни»: the specialist's own days off, their removal and the way to add one.
class TimeOffScreen extends StatefulWidget {
  const TimeOffScreen({super.key, required this.api});
  final JobsApi api;

  @override
  State<TimeOffScreen> createState() => _TimeOffScreenState();
}

class _TimeOffScreenState extends State<TimeOffScreen> {
  List<ProTimeOff>? _periods;
  Object? _error;
  bool _busy = false;

  /// The period the specialist tried to delete was already gone.
  bool _alreadyDeleted = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final periods = await widget.api.timeOff();
      if (!mounted) return;
      setState(() {
        _periods = periods;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      showRefreshFailed(context, e, _periods);
      setState(() => _error = e);
    }
  }

  Future<void> _retry() async {
    setState(() => _error = null);
    await _load();
  }

  Future<void> _add() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TimeOffAddScreen(api: widget.api)));
    if (!mounted) return;
    setState(() => _alreadyDeleted = false);
    await _load();
  }

  Future<void> _delete(ProTimeOff period, String label) async {
    if (_busy) return;
    final s = Strings.of(context);
    final confirmed = await ZV31Dialog.show(
      context,
      title: s['timeOffDeleteTitle'],
      body: s['timeOffDeleteBody'].replaceFirst('{period}', label),
      action: s['timeOffDelete'],
      back: s['timeOffCancel'],
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _alreadyDeleted = false;
    });
    var gone = false;
    try {
      await widget.api.removeTimeOff(period.id);
      gone = true;
    } catch (e) {
      if (!mounted) return;
      if (e is JobsApiException && e.code == 'time_off_not_found') {
        gone = true;
        _alreadyDeleted = true;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['timeOffFailed'])));
      }
    }
    if (!mounted) return;
    // dropped at once: the reload below may fail, and a removed period must not stay on screen
    if (gone) {
      _periods = [
        for (final p in _periods ?? const <ProTimeOff>[])
          if (p.id != period.id) p,
      ];
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.availability},
    onRefresh: _load,
    child: ScheduleTheme(child: Builder(builder: _page)),
  );

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final periods = _periods;
    final error = _error;
    return Scaffold(
      body: Column(
        children: [
          ZV31AppBar.back(
            title: s['timeOffTitle'],
            backLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: periods == null && error != null
                ? ProLoadErrorState(key: const Key('time-off-error'), error: error, onRetry: _retry)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      children: periods == null
                          ? [ZV31Skeleton(label: s['timeOffTitle'], hero: false)]
                          : _content(s, periods),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(Strings s, List<ProTimeOff> periods) {
    final today = CityTime.now();
    final add = TimeOffButton(key: const Key('time-off-add'), label: s['timeOffAdd'], onPressed: _busy ? null : _add);
    if (periods.isEmpty && !_alreadyDeleted) {
      return [
        ZV31State.empty(key: const Key('time-off-empty'), title: s['timeOffEmptyTitle'], body: s['timeOffEmptyBody']),
        const SizedBox(height: 12),
        add,
      ];
    }
    return [
      if (_alreadyDeleted) ...[
        TimeOffNotice(s['timeOffAlreadyDeleted'], key: const Key('time-off-gone'), announce: true),
        const SizedBox(height: 12),
      ],
      TimeOffNotice(s['timeOffNotice']),
      const SizedBox(height: 12),
      for (final p in periods) ...[_row(s, p, today), const SizedBox(height: 12)],
      add,
    ];
  }

  Widget _row(Strings s, ProTimeOff p, DateTime today) {
    final label = formatTimeOffPeriod(s.lang, p.startsOn, p.endsOn, today);
    return Semantics(
      button: true,
      child: ZV31ListRow(
        key: Key('time-off-${p.id}'),
        icon: ZV31Glyph.checkCircle,
        title: label,
        subtitle: s.plural('timeOffDays', p.days),
        trailing: s['timeOffDelete'],
        showChevron: false,
        onTap: _busy ? null : () => _delete(p, label),
      ),
    );
  }
}
