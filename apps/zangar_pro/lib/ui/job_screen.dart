import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'estimate_editor_screen.dart';
import 'job_map_screen.dart';
import 'pro_chrome.dart';
import 'job_fact.dart';
import 'job_problem_screen.dart';
import 'job_reschedule_screen.dart';
import 'photos_section.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'job_cards.dart';
import 'job_details_card.dart';
import 'job_progress.dart';
import 'job_status_banner.dart';
import 'job_client_screen.dart';
import 'assigned_job_card.dart';
import 'completed_job_screen.dart';
import 'job_estimate_banner.dart';
import 'job_photo_row.dart';
import 'job_final_report_screen.dart';
import 'job_decline_screen.dart';
import 'job_action_screen.dart';

/// One job. Big one-hand buttons for the next step only; every press goes to the server and the screen shows the server's answer.
class JobScreen extends StatefulWidget {
  const JobScreen({
    super.key,
    required this.job,
    required this.api,
    this.picker,
    this.uploader,
  });
  final Job job;
  final JobsApi api;
  final PhotoPicker? picker;
  final PhotoUploader? uploader;

  @override
  State<JobScreen> createState() => _JobScreenState();
}

class _JobScreenState extends State<JobScreen> {
  late Job _job = widget.job;
  late final PhotoPicker _picker = widget.picker ?? SystemPhotoPicker();
  late final PhotoUploader _uploader = widget.uploader ?? HttpPhotoUploader();
  bool _busy = false;
  bool _justCompleted = false;
  String? _message;
  List<Estimate> _estimates = const [];
  List<JobPhoto> _photos = const [];

  bool get _priceStage =>
      _job.status == JobStatus.arrived || _job.status == JobStatus.inProgress;

  bool get _hasOpen =>
      _estimates.any((e) => e.status == EstimateStatus.proposed);

  @override
  void initState() {
    super.initState();
    _loadEstimates();
  }

  Future<void> _loadEstimates() async {
    if (_job.status.index < JobStatus.arrived.index) return;
    try {
      final l = await widget.api.estimates(_job.id);
      if (mounted) setState(() => _estimates = l);
    } catch (_) {
      // the list is informational; actions still reach the server and report their own errors
    }
    try {
      final p = await widget.api.photos(_job.id);
      if (mounted) {
        setState(
          () => _photos = p
              .where((x) => x.status == PhotoStatus.uploaded)
              .toList(),
        );
      }
    } catch (_) {
      // counts are informational only
    }
  }

  String _label(Strings s, JobAction a) => s[a.name];

  /// B2: opens a platform-mediated call session; the dialog never shows a phone number.
  Future<void> _callCustomer() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() => _busy = true);
    CallSession? session;
    try {
      session = await widget.api.requestCall(_job.id);
    } catch (_) {
      session = null;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('job-call-dialog'),
        title: Text(s['callCustomer']),
        content: Text(
          session == null
              ? s['callFailed']
              : '${session.customerName ?? s['customer']}\n${s['callMockNote']}',
          key: const Key('job-call-message'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(s['close']),
          ),
        ],
      ),
    );
  }

  Future<String?> _thumbUrl(String photoId) async {
    try {
      return await widget.api.photoViewUrl(_job.id, photoId);
    } catch (_) {
      return null;
    }
  }

  /// Refs 46/52: one entry row per photo kind; opens its dedicated screen and
  /// refreshes the counts (final-report card included) on return.
  Future<void> _openPhotoKind(PhotoKind kind) async {
    await openPhotoKindScreen(
      context,
      job: _job,
      kind: kind,
      api: widget.api,
      picker: _picker,
      uploader: _uploader,
    );
    if (mounted) await _loadEstimates();
  }

  /// Ref 34: the customer sub-card opens the dedicated about-the-customer screen.
  Future<void> _openClient() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobClientScreen(api: widget.api, job: _job),
      ),
    );
  }

  Future<void> _openDirections() async {
    const channel = MethodChannel('kz.zangar.zangar_pro/directions');
    try {
      // The exact customer point wins; the street text is the fallback for orders without one.
      await channel.invokeMethod<void>('openDirections', {
        'street': _job.street.trim(),
        'latitude': _job.latitude,
        'longitude': _job.longitude,
      });
      return;
    } on PlatformException {
      // Android could not open a supported application.
    } on MissingPluginException {
      // Directions are available through Android intents.
    }
    if (!mounted) return;
    final s = Strings.of(context);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s['directionsFailed'])));
  }

  /// Applies a successful action result coming back from the confirm screen (refs 22/28/30/32)
  /// or from the inline complete dialog: the server answer replaces the local job wholesale.
  void _applyActionResult(Object result, JobAction action) {
    final s = Strings.of(context);
    if (result is JobHandedBack) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s['handedBack'])));
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _job = result as Job;
      if (action == JobAction.complete) _justCompleted = true;
    });
    _loadEstimates();
  }

  /// Shared failure path for inline actions and confirm-screen actions (refs 22/28/30/32):
  /// a stale job (409) reloads the server state instead of pretending the action worked.
  Future<void> _handleActionError(JobsApiException e) async {
    final s = Strings.of(context);
    if (!mounted) return;
    if (e.estimatePending) {
      _loadEstimates();
      setState(() {
        _busy = false;
        _message = s['pricePending'];
      });
      return;
    }
    if (e.invalidState || e.notFound) {
      // someone else changed the job (business reassigned or cancelled it): reload the truth
      try {
        final fresh = (await widget.api.list()).where((j) => j.id == _job.id);
        if (!mounted) return;
        if (fresh.isEmpty) {
          Navigator.of(context).pop();
          return;
        }
        setState(() {
          _job = fresh.first;
          _busy = false;
          _message = s['actionStale'];
        });
        return;
      } catch (_) {
        // fall through to the generic failure
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = s['actionFailed'];
    });
  }

  /// Ref 23: declining is a full screen with a required reason (the backend stores
  /// reason+comment on the decline audit event, API 1.57.0).
  Future<void> _confirmDecline() async {
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => JobDeclineScreen(api: widget.api, job: _job),
      ),
    );
    if (!mounted || result == null) return;
    if (result is JobsApiException) {
      await _handleActionError(result);
      return;
    }
    _applyActionResult(result, JobAction.decline);
  }

  Future<void> _propose() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EstimateEditorScreen(
          api: widget.api,
          jobId: _job.id,
          initialTitle: _job.serviceTitle,
          orderNumber: _job.orderNumber,
          job: _job,
          onCall: _callCustomer,
          onDirections: _openDirections,
        ),
      ),
    );
    if (sent == true) await _loadEstimates();
  }

  Future<void> _confirmThenRun(JobAction action) async {
    // Every action is a full screen, not a dialog: refs 22/28/30/32 via
    // JobActionScreen, decline via _confirmDecline (ref 23, wave 8) and
    // complete via the final report (ref 53) into its confirmation (ref 54, wave 11).
    if (action == JobAction.decline) {
      await _confirmDecline();
      return;
    }
    if (action == JobAction.complete) {
      await _loadEstimates(); // the report shows the server's estimate/photo truth
      if (!mounted) return;
      final result = await Navigator.of(context).push<Object>(
        MaterialPageRoute<Object>(
          builder: (_) => JobFinalReportScreen(
            api: widget.api,
            job: _job,
            estimates: _estimates,
            photos: _photos,
          ),
        ),
      );
      if (!mounted || result == null) return;
      if (result is JobsApiException) {
        await _handleActionError(result);
        return;
      }
      _applyActionResult(result, action);
      return;
    }
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => JobActionScreen(
          api: widget.api,
          job: _job,
          action: action,
          onDecline: action == JobAction.accept ? _confirmDecline : null,
          onCall: _callCustomer,
          onDirections: _openDirections,
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result is JobsApiException) {
      await _handleActionError(result);
      return;
    }
    _applyActionResult(result, action);
  }

  Future<void> _reportProblem() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => JobProblemScreen(api: widget.api, job: _job),
      ),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Strings.of(context)['requestSent'])),
      );
    }
  }

  Future<void> _requestReschedule() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => JobRescheduleScreen(api: widget.api, job: _job),
      ),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Strings.of(context)['requestSent'])),
      );
    }
  }

  Future<void> _withdraw(Estimate e) async {
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.api.withdraw(_job.id, e.id);
    } catch (_) {
      if (mounted) _message = s['priceFailed'];
    }
    await _loadEstimates();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (_justCompleted) {
      return CompletedJobScreen(job: _job, estimates: _estimates);
    }
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final actions = _job.nextActions;
    final next = actions
        .where((action) => action != JobAction.decline)
        .firstOrNull;
    final canDecline = actions.contains(JobAction.decline);
    final hasRejected = _estimates.any(
      (e) => e.status == EstimateStatus.rejected,
    );
    final approvedTotal = _estimates
        .where((e) => e.status == EstimateStatus.approved)
        .fold<int>(0, (a, e) => a + e.amountTenge);
    final approvedEstimate = _estimates
        .where((e) => e.status == EstimateStatus.approved)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 58,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: const ProBrandRow(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        children: [
          Row(
            children: [
              const BackButton(
                key: Key('job-back'),
                style: ButtonStyle(iconSize: WidgetStatePropertyAll(28)),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _job.status == JobStatus.assigned
                      ? s['jobDetailsNew']
                      : s['jobDetails'],
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_job.status == JobStatus.cancelled)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.md),
              child: ZCard(
                key: const Key('job-cancelled-banner'),
                child: Row(
                  children: [
                    Icon(Icons.cancel_outlined, color: z.danger),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s['cancelledTitle'],
                            style: t.titleSmall?.copyWith(color: z.danger),
                          ),
                          Text(s['cancelledBody'], style: t.bodyMedium),
                          if (_job.cancelReasonCategory != null)
                            Text(
                              '${s['cancelCategoryTitle']}: ${s['cancelCategory_${_job.cancelReasonCategory}']}',
                              key: const Key('job-cancel-category'),
                              style: t.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_job.status != JobStatus.accepted &&
              _job.status != JobStatus.completed &&
              _job.status != JobStatus.cancelled) ...[
            JobStatusBanner(
              status: _job.status,
              s: s,
              startedAt: _job.startedAt,
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          if (_job.status != JobStatus.assigned &&
              _job.status != JobStatus.cancelled) ...[
            JobProgress(
              status: _job.status,
              strings: s,
              stepTimes: {
                if (_job.acceptedAt != null)
                  JobStatus.accepted: _job.acceptedAt!,
                if (_job.enRouteAt != null) JobStatus.enRoute: _job.enRouteAt!,
                if (_job.arrivedAt != null) JobStatus.arrived: _job.arrivedAt!,
                if (_job.startedAt != null)
                  JobStatus.inProgress: _job.startedAt!,
              },
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          if (_job.status == JobStatus.enRoute) ...[
            // Ref 29: the route map panel under the stepper (a pin tile opening
            // the real route screen; the mock's live route line and ETA chip
            // need a device-location leg the job contract does not carry).
            InkWell(
              key: const Key('job-map-strip'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => JobMapScreen(
                    job: _job,
                    onDirections: _openDirections,
                    onCall: _callCustomer,
                  ),
                ),
              ),
              child: Container(
                height: 104,
                decoration: BoxDecoration(
                  color: ProPalette.tile(dark),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Icon(
                        Icons.location_on,
                        color: z.primary,
                        size: 44,
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: z.card,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.map_outlined,
                              color: z.primary,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              s['openOnMap'],
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: z.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          JobRefCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            // Ref 21: a fresh assignment is one single card (client/date/address/map/
            // description + in-card actions); lifecycle states keep the multi-card layout.
            child: _job.status == JobStatus.assigned
                ? AssignedJobCard(
                    job: _job,
                    busy: _busy,
                    onAccept: () => _confirmThenRun(JobAction.accept),
                    onDecline: _confirmDecline,
                    onDirections: _openDirections,
                    onCall: _callCustomer,
                  )
                : JobDetailsCard(
                    job: _job,
                    busy: _busy,
                    onClient: _openClient,
                    onCall: _callCustomer,
                    onDirections: _openDirections,
                  ),
          ),
          if (_priceStage || _estimates.isNotEmpty) ...[
            const SizedBox(height: ZSpace.md),
            Text(s['priceTitle'], style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            if (_estimates.isEmpty)
              Text(
                s['noEstimates'],
                style: t.bodyMedium?.copyWith(color: z.muted),
              ),
            for (final e in _estimates)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: ZCard(
                  key: Key('estimate-${e.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      JobEstimateBanner(estimate: e),
                      if (e.status != EstimateStatus.withdrawn)
                        const SizedBox(height: ZSpace.sm),
                      Text(
                        '${e.kind == EstimateKind.extra ? s['kindExtra'] : s['kindEstimate']}: ${e.title}',
                        style: t.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ProKit.money(e.amountTenge),
                              style: t.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (e.lines.isNotEmpty)
                            Text(
                              s['estItemsCount'].replaceAll(
                                '{n}',
                                '${e.lines.length}',
                              ),
                              style: t.bodyMedium?.copyWith(color: z.muted),
                            ),
                        ],
                      ),
                      if (e.note != null && e.note!.isNotEmpty)
                        Text(
                          e.note!,
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      for (final l in e.lines)
                        Text(
                          '${l.title} — ${l.qty} ${l.unit} × ${ProKit.money(l.unitPriceTenge)} = ${ProKit.money(l.totalTenge)}',
                          key: Key('estimate-line-${e.id}-${l.id ?? l.title}'),
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      const SizedBox(height: ZSpace.sm),
                      ZStatusBadge(
                        kind: switch (e.status) {
                          EstimateStatus.proposed => ZStatusKind.pending,
                          EstimateStatus.approved => ZStatusKind.success,
                          EstimateStatus.rejected => ZStatusKind.declined,
                          EstimateStatus.withdrawn => ZStatusKind.neutral,
                        },
                        label: s['pS${e.status.name}'],
                      ),
                      if (e.status == EstimateStatus.proposed)
                        TextButton(
                          key: Key('withdraw-${e.id}'),
                          onPressed: _busy ? null : () => _withdraw(e),
                          child: Text(s['withdraw']),
                        ),
                    ],
                  ),
                ),
              ),
            if (_priceStage && !_hasOpen && hasRejected)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: Text(
                  s['rejectedHint'],
                  style: t.bodyMedium?.copyWith(color: z.danger),
                ),
              ),
            if (_priceStage && !_hasOpen)
              OutlinedButton(
                key: const Key('propose-price'),
                onPressed: _busy ? null : _propose,
                child: Text(
                  hasRejected ? s['newEstimateAfterReject'] : s['proposePrice'],
                ),
              ),
          ],
          if (_job.status == JobStatus.inProgress) ...[
            const SizedBox(height: ZSpace.md),
            ZCard(
              key: const Key('final-report'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s['finalReportTitle'], style: t.titleMedium),
                  const SizedBox(height: ZSpace.sm),
                  JobFact(
                    icon: Icons.photo_library_outlined,
                    value:
                        '${s['photosBefore']}: ${_photos.where((p) => p.kind == PhotoKind.before).length}',
                  ),
                  const SizedBox(height: ZSpace.xs),
                  JobFact(
                    icon: Icons.photo_library_outlined,
                    value:
                        '${s['photosAfter']}: ${_photos.where((p) => p.kind == PhotoKind.after).length}',
                  ),
                  if (approvedEstimate != null &&
                      approvedEstimate.lines.isNotEmpty) ...[
                    const SizedBox(height: ZSpace.sm),
                    // Ref 53: completed works checklist from the approved estimate lines.
                    if (approvedEstimate.lines.any(
                      (l) => l.kind == EstimateLineKind.service,
                    )) ...[
                      Text(
                        s['doneWorksTitle'],
                        style: t.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: ZSpace.xs),
                      for (final l in approvedEstimate.lines)
                        if (l.kind == EstimateLineKind.service)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  size: 18,
                                  color: z.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(l.title)),
                                Text(
                                  '${l.qty} ${l.unit}',
                                  style: t.bodySmall?.copyWith(color: z.muted),
                                ),
                              ],
                            ),
                          ),
                    ],
                    if (approvedEstimate.lines.any(
                      (l) => l.kind == EstimateLineKind.material,
                    )) ...[
                      const SizedBox(height: ZSpace.xs),
                      Text(
                        s['doneMaterialsTitle'],
                        style: t.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: ZSpace.xs),
                      for (final l in approvedEstimate.lines)
                        if (l.kind == EstimateLineKind.material)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Expanded(child: Text(l.title)),
                                Text(
                                  '${l.qty} ${l.unit}',
                                  style: t.bodySmall?.copyWith(color: z.muted),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  ProKit.money(l.totalTenge),
                                  style: t.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                    const SizedBox(height: ZSpace.xs),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: ProPalette.tile(dark),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s['doneTotalLabel'],
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: z.ink,
                              ),
                            ),
                          ),
                          Text(
                            ProKit.money(approvedTotal),
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: z.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (approvedTotal > 0) ...[
                    const SizedBox(height: ZSpace.xs),
                    JobFact(
                      icon: Icons.request_quote_outlined,
                      value:
                          '${s['approvedEstimateTotal']}: ${ProKit.money(approvedTotal)}',
                    ),
                  ],
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    s['reportNote'],
                    style: t.bodySmall?.copyWith(color: z.muted),
                  ),
                ],
              ),
            ),
          ],
          if (_job.status == JobStatus.assigned ||
              _job.status == JobStatus.accepted ||
              _job.status == JobStatus.enRoute ||
              _job.status == JobStatus.arrived ||
              _job.status == JobStatus.inProgress) ...[
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_job.status == JobStatus.assigned ||
                      _job.status == JobStatus.accepted) ...[
                    OutlinedButton.icon(
                      key: const Key('job-reschedule-request'),
                      onPressed: _busy ? null : _requestReschedule,
                      icon: const Icon(Icons.date_range_outlined),
                      label: Text(s['requestReschedule']),
                    ),
                    const SizedBox(height: ZSpace.sm),
                  ],
                  OutlinedButton.icon(
                    key: const Key('job-problem-report'),
                    onPressed: _busy ? null : _reportProblem,
                    icon: const Icon(Icons.warning_amber_outlined),
                    label: Text(s['reportProblem']),
                  ),
                ],
              ),
            ),
          ],
          if (_job.status.index >= JobStatus.arrived.index) ...[
            const SizedBox(height: ZSpace.md),
            // Refs 46/52: photo evidence opens per-kind dedicated screens
            // (capturing/uploading there); this card shows the counts and
            // thumbnails like the ref-33 photo strip.
            ZCard(
              key: const Key('job-photos-entry'),
              child: Column(
                children: [
                  for (var i = 0; i < PhotoKind.values.length; i++) ...[
                    if (i > 0) Divider(color: z.outline.withValues(alpha: 0.5)),
                    JobPhotoRow(
                      photos: _photos,
                      kind: PhotoKind.values[i],
                      onOpen: _openPhotoKind,
                      thumbnail: _thumbUrl,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: actions.isEmpty && _message == null
          ? null
          : _job.status == JobStatus.assigned && _message == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(ZSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_message != null)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: actions.isEmpty ? 0 : ZSpace.sm,
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _message!,
                            key: const Key('job-message'),
                            style: t.bodyMedium?.copyWith(
                              color: z.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    if (actions.isNotEmpty && _job.status != JobStatus.assigned)
                      LayoutBuilder(
                        builder: (context, bounds) {
                          final primary = next == null
                              ? null
                              : FilledButton(
                                  key: Key('action-${next.name}'),
                                  onPressed: _busy
                                      ? null
                                      : () => _confirmThenRun(next),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size.fromHeight(52),
                                    backgroundColor: const Color(0xFF028156),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(26),
                                    ),
                                    textStyle: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  child: Text(
                                    _busy ? '…' : _label(s, next),
                                    textAlign: TextAlign.center,
                                  ),
                                );
                          final decline = canDecline
                              ? OutlinedButton(
                                  key: const Key('action-decline'),
                                  onPressed: _busy ? null : _confirmDecline,
                                  child: Text(
                                    s['decline'],
                                    textAlign: TextAlign.center,
                                  ),
                                )
                              : null;
                          if (primary != null &&
                              decline != null &&
                              bounds.maxWidth >= 280 &&
                              MediaQuery.textScalerOf(context).scale(16) <=
                                  20) {
                            return Row(
                              children: [
                                Expanded(child: decline),
                                const SizedBox(width: ZSpace.sm),
                                Expanded(child: primary),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ?primary,
                              if (primary != null && decline != null)
                                const SizedBox(height: ZSpace.sm),
                              ?decline,
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
