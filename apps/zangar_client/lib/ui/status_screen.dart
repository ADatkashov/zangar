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
    };
    final body = switch (_r.status) {
      BookingStatus.pending => s['pendingBody'],
      BookingStatus.confirmed => '${d.service.masterName} ${s['confirmedBody']}',
      BookingStatus.declined => s['declinedBody'],
      BookingStatus.cancelled => '',
    };
    final confirmed = _r.status == BookingStatus.confirmed;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg),
        children: [
          Text(title, key: const Key('status-title'), style: t.headlineMedium),
          const SizedBox(height: ZSpace.md),
          Align(alignment: Alignment.centerLeft, child: StatusChip(key: const Key('status-chip'), status: _r.status, label: statusLabel(s, _r.status))),
          if (body.isNotEmpty) ...[const SizedBox(height: ZSpace.md), Text(body, key: const Key('status-body'), style: t.bodyLarge)],
          if (_r.status == BookingStatus.pending || confirmed) ...[
            const SizedBox(height: ZSpace.lg),
            _Step(label: s['stepSent'], state: _StepState.done),
            _Step(label: confirmed ? s['stepConfirmed'] : s['stepPending'], state: confirmed ? _StepState.done : _StepState.current),
            if (!confirmed) _Step(label: s['statusConfirmed'], state: _StepState.upcoming, last: true),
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
          if (_failed) ...[const SizedBox(height: ZSpace.md), Text(s['statusRefreshFailed'], key: const Key('status-refresh-failed'))],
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
      _StepState.done => (Icons.check_circle, ZColors.confirmedFg),
      _StepState.current => (Icons.schedule, ZColors.pendingFg),
      _StepState.upcoming => (Icons.radio_button_unchecked, ZColors.muted),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Icon(icon, color: color),
        const SizedBox(width: ZSpace.md),
        Expanded(child: Text(label, style: TextStyle(fontWeight: state == _StepState.current ? FontWeight.w700 : FontWeight.w500, color: state == _StepState.upcoming ? ZColors.muted : ZColors.ink))),
      ]),
    );
  }
}
