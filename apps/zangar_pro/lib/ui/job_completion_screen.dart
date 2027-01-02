import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'estimate_detail_screen.dart' show confirmWithdrawEstimate;
import 'estimate_parts.dart';
import 'job_completion_gate.dart';
import 'job_work_rows.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'report_photos.dart';
import 'slide_action.dart';
import 'stages_screen.dart';
import 'strings.dart';

/// V3.1 «Завершение работы»: the review before completing, or why it cannot be completed yet (no estimate, waiting
/// for the customer, rejected). Performs the complete action itself and pops the server's job or error.
class JobCompletionScreen extends StatefulWidget {
  const JobCompletionScreen({
    super.key,
    required this.api,
    required this.job,
    required this.estimates,
    required this.photos,
    required this.onPropose,
    required this.onOpen,
    required this.onWithdraw,
  });
  final JobsApi api;
  final Job job;
  final List<Estimate> estimates;
  final List<JobPhoto> photos;
  final Future<void> Function() onPropose;
  final Future<void> Function(Estimate) onOpen;
  final Future<void> Function(Estimate) onWithdraw;

  @override
  State<JobCompletionScreen> createState() => _JobCompletionScreenState();
}

class _JobCompletionScreenState extends State<JobCompletionScreen> {
  late List<Estimate> _estimates = widget.estimates;
  AgreedPrice? _price; // null while loading: completion waits for it
  bool _busy = false;
  bool _photosOpen = false;
  WorkReport? _report; // the stages row is absent until the server has named some
  // View links are asked for only once the photos row is opened.
  late final Future<String?> _beforeUrl = _urlFor(PhotoKind.before);
  late final Future<String?> _afterUrl = _urlFor(PhotoKind.after);

  Future<String?> _urlFor(PhotoKind kind) async {
    final first = widget.photos.where((p) => p.kind == kind && p.status == PhotoStatus.uploaded).firstOrNull;
    if (first == null) return null;
    try {
      return await widget.api.photoViewUrl(widget.job.id, first.id);
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<AgreedPrice> _loadPrice() async {
    final payments = jobPaymentsOf(widget.api);
    if (payments == null) return (known: false, tenge: null);
    try {
      return (known: true, tenge: (await payments.payment(widget.job.id)).amountTenge);
    } catch (_) {
      return (known: false, tenge: null);
    }
  }

  Future<void> _reload() async {
    var estimates = _estimates;
    try {
      estimates = await widget.api.estimates(widget.job.id);
    } catch (_) {
      // keep what is shown
    }
    final price = await _loadPrice();
    if (!mounted) return;
    unawaited(_loadStages()); // informational only: completion never waits for it
    setState(() {
      _estimates = estimates;
      _price = price;
    });
  }

  Future<void> _loadStages() async {
    final api = jobStagesOf(widget.api);
    if (api == null) return;
    try {
      final report = await api.workReport(widget.job.id);
      if (mounted) setState(() => _report = report);
    } on Object {
      // keep what is shown
    }
  }

  Future<void> _openStages() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StagesScreen(api: jobStagesOf(widget.api)!, job: widget.job)),
    );
    if (mounted) await _loadStages();
  }

  Future<void> _then(Future<void> Function() step) async {
    await step();
    if (mounted) await _reload();
  }

  Future<void> _complete() async {
    if (_busy) return; // one request at a time
    setState(() => _busy = true);
    Object result;
    try {
      result = await widget.api.act(widget.job.id, JobAction.complete);
    } on JobsApiException catch (e) {
      result = e;
    } catch (_) {
      result = const JobsApiException(0, 'offline');
    }
    if (mounted) Navigator.pop(context, result);
  }

  Widget _slide(Strings s, VoidCallback? onConfirmed, {bool alternative = true}) => SlideAction(
    label: s['finishAction'],
    tapLabel: alternative ? s['todaySlideAlternative'] : null,
    cancelLabel: s['slideConfirmCancel'],
    onConfirmed: onConfirmed,
  );

  @override
  Widget build(BuildContext context) {
    final price = _price;
    return RealtimeRefresh(
      topics: const {RealtimeTopics.order, RealtimeTopics.payment},
      bookingId: widget.job.id,
      onRefresh: _reload,
      child: switch (price == null ? CompletionGate.open : completionGate(_estimates, price)) {
        CompletionGate.open => _review(context),
        final gate => _blocked(context, gate),
      },
    );
  }

  Widget _review(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final approved = _estimates.where((e) => e.status == EstimateStatus.approved).toList();
    final lines = [for (final e in approved) ...e.lines];
    int sum(EstimateLineKind k) => lines.where((l) => l.kind == k).fold(0, (a, l) => a + l.totalTenge);
    final approvedTotal = approved.fold<int>(0, (a, e) => a + e.amountTenge);
    // The server's amount wins: a fixed price plus extra work, or a promo discount, is only there.
    final total = _price?.tenge ?? (approved.isEmpty ? null : approvedTotal);
    int photos(PhotoKind k) => widget.photos.where((p) => p.kind == k && p.status == PhotoStatus.uploaded).length;
    final headline = approved.where((e) => e.kind == EstimateKind.estimate).firstOrNull?.title ?? widget.job.serviceTitle;
    return DockedScaffold(
      appBar: proV31BackAppBar(context, s['finishTitle']),
      actions: [_slide(s, _busy || _price == null ? null : _complete)],
      children: [
        Text(headline, style: ZV31Text.title.copyWith(color: z.ink)),
        const SizedBox(height: 8),
        if (_report case final report? when report.stages.isNotEmpty)
          ZV31ListRow(
            key: const Key('finish-stages'),
            icon: ZV31Glyph.checkCircle,
            title: s['finishStages'],
            subtitle: stagesRowSubtitle(s, report),
            onTap: _openStages,
          ),
        ZV31ListRow(
          key: const Key('finish-photos'),
          icon: ZV31Glyph.camera,
          title: s['finishPhotos'],
          subtitle: s['finishPhotoCounts']
              .replaceAll('{before}', '${photos(PhotoKind.before)}')
              .replaceAll('{after}', '${photos(PhotoKind.after)}'),
          onTap: () => setState(() => _photosOpen = !_photosOpen),
        ),
        if (_photosOpen) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              reportPhotoGroup(context, s, s['photosBefore'], photos(PhotoKind.before), _beforeUrl),
              reportPhotoGroup(context, s, s['photosAfter'], photos(PhotoKind.after), _afterUrl),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (lines.any((l) => l.kind == EstimateLineKind.service))
          AmountRow(s['subtotalWorks'], ProKit.money(sum(EstimateLineKind.service))),
        if (lines.any((l) => l.kind == EstimateLineKind.material))
          AmountRow(s['subtotalMaterials'], ProKit.money(sum(EstimateLineKind.material))),
        if (total != null) AmountRow(s['lineTotal'], ProKit.money(total), strong: true, valueKey: const Key('finish-total')),
        const SizedBox(height: 8),
        ZNotice(key: const Key('finish-note'), body: s['finishIrreversible']),
      ],
    );
  }

  Widget _blocked(BuildContext context, CompletionGate gate) {
    final s = Strings.of(context);
    final (title, body, status) = switch (gate) {
      CompletionGate.pending => ('gatePendingTitle', 'gatePendingBody', EstimateStatus.proposed),
      CompletionGate.rejected => ('gateRejectedTitle', 'gateRejectedBody', EstimateStatus.rejected),
      _ => ('gateNoneTitle', 'gateNoneBody', null),
    };
    final estimate = _estimates.where((e) => e.status == status).lastOrNull;
    return DockedScaffold(
      appBar: proV31BackAppBar(context, s['finishTitle']),
      actions: [
        _slide(s, null, alternative: false),
        if (gate == CompletionGate.pending)
          TextButton(
            key: const Key('finish-withdraw'),
            onPressed: () async {
              if (estimate != null && await confirmWithdrawEstimate(context)) await _then(() => widget.onWithdraw(estimate));
            },
            child: Text(s['estCancel']),
          )
        else
          TextButton(key: const Key('finish-propose'), onPressed: () => _then(widget.onPropose), child: Text(s['gatePropose'])),
      ],
      children: [
        ZNotice(key: const Key('finish-blocked'), tone: ZV31Tone.warning, title: s[title], body: s[body]),
        if (estimate != null) ...[
          const SizedBox(height: 8),
          ZV31ListRow(
            key: const Key('finish-estimate'),
            icon: ZV31Glyph.list,
            title: s['gateEstimateRow'].replaceAll('{sum}', ProKit.money(estimate.amountTenge)),
            subtitle: s[gate == CompletionGate.pending ? 'estPendingPill' : 'estTagRejected'],
            onTap: () => _then(() => widget.onOpen(estimate)),
          ),
        ],
      ],
    );
  }
}
