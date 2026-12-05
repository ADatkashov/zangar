import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import 'components.dart';
import 'requests_tab.dart' show statusLabel;
import 'strings.dart';
import 'strings_booking.dart';
import 'theme.dart';

/// Request status. The status is whatever the server last said; "Подтверждена" appears only after the partner confirmed.
class StatusScreen extends StatefulWidget {
  const StatusScreen({super.key, required this.request, this.justSent = false});
  final BookingRequest request;
  final bool justSent;

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  late BookingRequest _r = widget.request;
  bool _refreshing = false;
  bool _failed = false;

  Future<void> _refresh() async {
    if (_refreshing) return;
    final api = BookingScope.of(context).api;
    setState(() {
      _refreshing = true;
      _failed = false;
    });
    try {
      final r = await api.refresh(_r.id);
      if (!mounted) return;
      setState(() {
        _r = r;
        _refreshing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _failed = true;
      });
    }
  }

  /// Lifecycle steps in server order. Everything before the current status is done, the current one is highlighted.
  List<Widget> _timeline(Strings s) {
    final pending = _r.status == BookingStatus.pending;
    // (label, rank). While pending an extra upcoming row shows what the master still has to do.
    final steps = <(String, int)>[
      (s['stepSent'], 0),
      (pending ? s['stepPending'] : s['stepConfirmed'], 1),
      if (pending) (s['statusConfirmed'], 2),
      (s['stepAssigned'], 3),
      (s['stepEnRoute'], 5),
      (s['stepArrived'], 6),
      (s['stepInProgress'], 7),
      (s['stepCompleted'], 8),
    ];
    // `accepted` has no own row: it keeps "assigned" as the highlighted step.
    final rank = switch (_r.status) {
      BookingStatus.pending => 1,
      BookingStatus.confirmed => 2,
      BookingStatus.assigned => 3,
      BookingStatus.accepted => 4,
      BookingStatus.enRoute => 5,
      BookingStatus.arrived => 6,
      BookingStatus.inProgress => 7,
      BookingStatus.completed => 9,
      _ => 0,
    };
    final isConfirmedOnly = _r.status == BookingStatus.confirmed;
    return [
      for (var i = 0; i < steps.length; i++)
        _Step(
          label: steps[i].$1,
          state: steps[i].$2 < rank && !(rank == 4 && steps[i].$2 == 3)
              ? _StepState.done
              : (!isConfirmedOnly && (steps[i].$2 == rank || (rank == 4 && steps[i].$2 == 3)) ? _StepState.current : _StepState.upcoming),
          last: i == steps.length - 1,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final d = _r.draft;
    final title = switch (_r.status) {
      BookingStatus.pending => s['sentTitle'],
      BookingStatus.confirmed => s['confirmedTitle'],
      BookingStatus.declined => s['declinedTitle'],
      BookingStatus.cancelled => s['cancelledTitle2'],
      _ => statusLabel(s, _r.status),
    };
    final body = switch (_r.status) {
      BookingStatus.pending => s['pendingBody'],
      BookingStatus.confirmed => '${d.service.masterName} ${s['confirmedBody']}',
      BookingStatus.declined => s['declinedBody'],
      BookingStatus.cancelled => '',
      BookingStatus.assigned => s['assignedBody'],
      BookingStatus.accepted => s['acceptedBody'],
      BookingStatus.enRoute => s['enRouteBody'],
      BookingStatus.arrived => s['arrivedBody'],
      BookingStatus.inProgress => s['inProgressBody'],
      BookingStatus.completed => s['completedBody'],
    };
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg),
        children: [
          Text(title, key: const Key('status-title'), style: t.headlineMedium),
          const SizedBox(height: ZSpace.md),
          Align(alignment: Alignment.centerLeft, child: StatusChip(key: const Key('status-chip'), status: _r.status, label: statusLabel(s, _r.status))),
          if (_failed) ...[const SizedBox(height: ZSpace.md), Text(s['statusRefreshFailed'], key: const Key('status-refresh-failed'))],
          if (body.isNotEmpty) ...[const SizedBox(height: ZSpace.md), Text(body, key: const Key('status-body'), style: t.bodyLarge)],
          if (_r.status != BookingStatus.declined && _r.status != BookingStatus.cancelled) ...[
            const SizedBox(height: ZSpace.lg),
            ..._timeline(s),
          ],
          const SizedBox(height: ZSpace.lg),
          ZCard(
            child: Column(children: [
              SummaryRow(label: s['rowService'], value: d.service.title),
              const Divider(height: 1),
              SummaryRow(label: s['rowDate'], value: '${formatDay(s.lang, d.slot)}, ${formatTime(d.slot)}'),
              const Divider(height: 1),
              SummaryRow(label: s['rowAddress'], value: d.address),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            OutlinedButton(key: const Key('check-status'), onPressed: _refreshing ? null : _refresh, child: Text(s['checkStatus'])),
            const SizedBox(height: ZSpace.sm),
            FilledButton(key: const Key('to-requests'), onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst), child: Text(s['toMyRequests'])),
          ]),
        ),
      ),
    );
  }
}

enum _StepState { done, current, upcoming }

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.state, this.last = false});
  final String label;
  final _StepState state;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (state) {
      _StepState.done => (Icons.check_circle, ZangarColors.of(context).confirmed.fg),
      _StepState.current => (Icons.schedule, ZangarColors.of(context).pending.fg),
      _StepState.upcoming => (Icons.radio_button_unchecked, ZangarColors.of(context).muted),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Icon(icon, color: color),
        const SizedBox(width: ZSpace.md),
        Expanded(child: Text(label, style: TextStyle(fontWeight: state == _StepState.current ? FontWeight.w700 : FontWeight.w500, color: state == _StepState.upcoming ? ZangarColors.of(context).muted : ZangarColors.of(context).ink))),
      ]),
    );
  }
}
