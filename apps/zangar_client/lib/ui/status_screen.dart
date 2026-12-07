import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show EvidencePhoto, EvidencePhotos;

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../booking/scope.dart';
import 'components.dart';
import 'feedback_section.dart';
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
  List<PriceProposal> _prices = const [];
  bool _deciding = false;
  String? _priceMessage;

  bool get _priceStage => const {BookingStatus.arrived, BookingStatus.inProgress, BookingStatus.completed}.contains(_r.status);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPrices());
  }

  Future<void> _loadPrices() async {
    if (!mounted || !_priceStage) return;
    try {
      final l = await BookingScope.of(context).api.prices(_r.id);
      if (mounted) setState(() => _prices = l);
    } catch (_) {
      // informational: the decision itself reports its own errors
    }
  }

  Future<void> _decide(PriceProposal p, bool approve) async {
    if (_deciding) return;
    final s = Strings.of(context);
    final api = BookingScope.of(context).api;
    if (!approve) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s['priceRejectTitle']),
          content: Text(s['priceRejectBody']),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s['priceBack'])),
            TextButton(key: const Key('price-reject-confirm'), onPressed: () => Navigator.pop(ctx, true), child: Text(s['priceReject'])),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    setState(() {
      _deciding = true;
      _priceMessage = null;
    });
    try {
      await api.decidePrice(_r.id, p.id, approve: approve);
      await _loadPrices();
      if (mounted) setState(() => _deciding = false);
    } on BookingApiException catch (e) {
      await _loadPrices();
      if (!mounted) return;
      setState(() {
        _deciding = false;
        _priceMessage = (e.status == 409 || e.status == 404) ? s['priceStale'] : s['priceFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _deciding = false;
        _priceMessage = s['priceFailed'];
      });
    }
  }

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
      _loadPrices();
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

  Widget _photos(BuildContext context) {
    final s = Strings.of(context);
    final api = BookingScope.of(context).api;
    String kind(String k) => s[switch (k) { 'before' => 'photoBefore', 'after' => 'photoAfter', _ => 'photoEvidence' }];
    return EvidencePhotos(
      key: ValueKey('photos-${_r.id}'),
      load: () async => [for (final p in await api.photos(_r.id)) EvidencePhoto(id: p.id, kindLabel: kind(p.kind), sizeBytes: p.sizeBytes)],
      viewUrl: (photoId) => api.photoViewUrl(_r.id, photoId),
      title: s['photosTitle'],
      emptyText: s['photosEmpty'],
      errorText: s['photosError'],
      retryLabel: s['retry'],
      viewFailedText: s['photoViewFailed'],
      closeLabel: s['photoClose'],
    );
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
          if (_prices.isNotEmpty) ...[
            const SizedBox(height: ZSpace.lg),
            Text(s['priceSection'], style: t.titleMedium),
            if (_prices.any((p) => p.status == PriceStatus.proposed)) ...[
              const SizedBox(height: ZSpace.sm),
              Text(s['priceNeedsDecision'], key: const Key('price-needs-decision'), style: t.bodyMedium),
            ],
            for (final p in _prices)
              Padding(
                padding: const EdgeInsets.only(top: ZSpace.sm),
                child: ZCard(
                  key: Key('price-${p.id}'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${p.kind == PriceKind.extra ? s['priceKindExtra'] : s['priceKindEstimate']}: ${p.title}', style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                    Text(formatPrice(p.amountTenge), style: t.titleMedium),
                    if (p.note != null && p.note!.isNotEmpty) Text(p.note!, style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
                    const SizedBox(height: ZSpace.sm),
                    if (p.status == PriceStatus.proposed)
                      Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
                        FilledButton(key: Key('price-approve-${p.id}'), onPressed: _deciding ? null : () => _decide(p, true), child: Text(s['priceApprove'])),
                        OutlinedButton(key: Key('price-reject-${p.id}'), onPressed: _deciding ? null : () => _decide(p, false), child: Text(s['priceReject'])),
                      ])
                    else
                      Text(
                        switch (p.status) {
                          PriceStatus.approved => s['priceApproved'],
                          PriceStatus.rejected => s['priceRejected'],
                          _ => s['priceWithdrawn'],
                        },
                        key: Key('price-state-${p.id}'),
                        style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                  ]),
                ),
              ),
            if (_priceMessage != null) ...[
              const SizedBox(height: ZSpace.sm),
              Text(_priceMessage!, key: const Key('price-message'), style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).danger, fontWeight: FontWeight.w600)),
            ],
          ],
          if (_r.status == BookingStatus.arrived || _r.status == BookingStatus.inProgress || _r.status == BookingStatus.completed) ...[
            const SizedBox(height: ZSpace.lg),
            _photos(context),
          ],
          if (_r.status == BookingStatus.completed) ...[
            const SizedBox(height: ZSpace.lg),
            FeedbackSection(key: const Key('feedback-section'), bookingId: _r.id),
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
