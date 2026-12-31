import 'package:zangar_calendar/zangar_calendar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'estimate_editor_screen.dart';
import 'pro_chrome.dart';
import 'job_problem_screen.dart';
import 'job_reschedule_screen.dart';
import 'photo_kind_screen.dart';
import 'strings.dart';
import 'job_cards.dart';
import 'job_details_card.dart';
import 'job_maps.dart';
import 'job_progress.dart';
import 'job_work_cards.dart';
import 'job_status_banner.dart';
import 'job_client_screen.dart';
import 'assigned_job_card.dart';
import 'client_photos_card.dart';
import 'completed_job_screen.dart';
import 'job_screen_cards.dart';
import 'job_active_summary.dart';
import 'job_final_report_screen.dart';
import 'job_decline_screen.dart';
import 'job_action_screen.dart';
import 'job_cancellation_card.dart';
import 'job_estimate_tile.dart';
import 'job_report_card.dart';
import 'job_accepted_view.dart';
import 'job_action_bar.dart';
import 'job_payment_card.dart';
import 'estimate_detail_live.dart';
import 'job_call_dialog.dart';
import 'job_chat.dart';
import 'job_gone_view.dart';
import 'job_snapshot.dart';
import 'location_sharing_card.dart';
import 'location_sharing_scope.dart';

/// One job. Big one-hand buttons for the next step only; every press goes to the server and the screen shows the server's answer.
class JobScreen extends StatefulWidget {
  const JobScreen({super.key, required this.job, required this.api, this.picker, this.uploader, this.initialAction});
  final Job job;
  final JobsApi api;
  final PhotoPicker? picker;
  final PhotoUploader? uploader;

  /// Opens straight into this step (the Today screen's «Работа выполнена» goes to the final report).
  final JobAction? initialAction;

  @override
  State<JobScreen> createState() => _JobScreenState();
}

class _JobScreenState extends State<JobScreen> {
  late Job _job = widget.job;
  late final PhotoPicker _picker = widget.picker ?? SystemPhotoPicker(_job.id);
  late final PhotoUploader _uploader = widget.uploader ?? HttpPhotoUploader();
  bool _busy = false;
  bool _justCompleted = false;
  bool _gone = false; // taken off this specialist while a screen was open above
  String? _message;
  List<Estimate> _estimates = const [];
  List<JobPhoto> _photos = const [];

  bool get _priceStage => _job.status == JobStatus.arrived || _job.status == JobStatus.inProgress;

  bool get _hasOpen => _estimates.any((e) => e.status == EstimateStatus.proposed);

  @override
  void initState() {
    super.initState();
    _loadEstimates();
    // The first frame is not built yet, so the state is still mounted when the callback runs.
    for (final step in _job.nextActions.where((a) => a == widget.initialAction)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _confirmThenRun(step));
    }
  }

  Future<void> _loadEstimates() async {
    if (_job.status.index < JobStatus.arrived.index) return;
    try {
      final l = await widget.api.estimates(_job.id);
      if (mounted && !sameEstimates(l, _estimates)) setState(() => _estimates = l);
    } catch (_) {
      // the list is informational; actions still reach the server and report their own errors
    }
    try {
      final p = await widget.api.photos(_job.id);
      final uploaded = p.where((x) => x.status == PhotoStatus.uploaded).toList();
      if (mounted && !samePhotos(uploaded, _photos)) setState(() => _photos = uploaded);
    } catch (_) {
      // counts are informational only
    }
  }

  /// Silent re-read after somebody else changed the order. An action in flight wins: its answer is newer.
  Future<void> _refresh() async {
    if (_busy || _justCompleted || _gone) return;
    final before = _job;
    final found = (await widget.api.list()).where((j) => j.id == before.id).firstOrNull;
    if (!mounted || _busy || !identical(before, _job)) return;
    if (found == null) {
      if (before.status != JobStatus.completed && before.status != JobStatus.cancelled) _leave();
      return;
    }
    if (!sameJob(found, before)) {
      setState(() {
        _job = found;
        _message = null;
      });
      await LocationSharingScope.read(context)?.observe(found);
    }
    await _loadEstimates();
  }

  void _leave() {
    LocationSharingScope.read(context)?.verify();
    if (ModalRoute.of(context)?.isCurrent != true) {
      setState(() => _gone = true);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['jobGoneTitle'])));
    Navigator.of(context).pop();
  }

  /// B2: opens a platform-mediated call session; the dialog never shows a phone number.
  Future<void> _callCustomer() async {
    if (_busy) return;
    setState(() => _busy = true);
    final session = await widget.api.requestCall(_job.id).then<CallSession?>((v) => v, onError: (_) => null);
    if (!mounted) return;
    setState(() => _busy = false);
    await showJobCallDialog(context, session);
  }

  Future<String?> _thumbUrl(String photoId) =>
      widget.api.photoViewUrl(_job.id, photoId).then<String?>((url) => url, onError: (_) => null);

  /// Refs 46/52: one entry row per photo kind; opens its dedicated screen and
  /// refreshes the counts (final-report card included) on return.
  Future<void> _openPhotoKind(PhotoKind kind) async {
    final report = await openPhotoKindScreen(context, job: _job, kind: kind, api: widget.api, picker: _picker, uploader: _uploader);
    if (!mounted) return;
    await (report == true ? _confirmThenRun(JobAction.complete) : _loadEstimates());
  }

  /// Ref 34: the customer sub-card opens the dedicated about-the-customer screen.
  Future<void> _openClient() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobClientScreen(api: widget.api, job: _job),
      ),
    );
  }

  Future<void> _openDirections() => openJobMap(context, _job);

  /// Applies a successful action result coming back from the confirm screen (refs 22/28/30/32)
  /// or from the inline complete dialog: the server answer replaces the local job wholesale.
  void _applyActionResult(Object result, JobAction action) {
    final s = Strings.of(context);
    if (result is Job || result is JobHandedBack) ZHaptics.success();
    if (result is JobHandedBack) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['handedBack'])));
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _job = result as Job;
      if (action == JobAction.complete) _justCompleted = true;
    });
    LocationSharingScope.read(context)?.observe(_job);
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
      setState(() => _busy = true); // a second tap must not stack a second report
      await _loadEstimates(); // the report shows the server's estimate/photo truth
      if (!mounted) return;
      setState(() => _busy = false);
      final result = await Navigator.of(context).push<Object>(
        MaterialPageRoute<Object>(
          builder: (_) => JobFinalReportScreen(api: widget.api, job: _job, estimates: _estimates, photos: _photos),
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

  /// A slid step is its own confirmation: it is sent at once, the server's answer replaces the job.
  Future<void> _send(JobAction action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await widget.api.act(_job.id, action);
      if (!mounted) return;
      _applyActionResult(result, action);
      setState(() => _busy = false);
    } on JobsApiException catch (e) {
      await _handleActionError(e);
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = Strings.of(context)['actionFailed'];
        });
      }
    }
  }

  Future<void> _reportProblem() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => JobProblemScreen(api: widget.api, job: _job),
      ),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['requestSent'])));
    }
  }

  Future<void> _requestReschedule() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => JobRescheduleScreen(api: widget.api, job: _job),
      ),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['requestSent'])));
    }
  }

  void _openEstimate(Estimate e) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => liveEstimateDetail(
          api: widget.api,
          job: _job,
          estimate: e,
          canRevise: _priceStage,
          onWithdraw: _withdraw,
          onRevise: () { Navigator.of(context).pop(); _propose(); },
        ),
      ),
    );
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

  Widget _photosCard() => _job.status == JobStatus.inProgress
      ? JobWorkPhotosCard(photos: _photos, onOpen: _openPhotoKind, thumbnail: _thumbUrl)
      : JobPhotosCard(photos: _photos, onOpen: _openPhotoKind, thumbnail: _thumbUrl);

  String _title(Strings s) {
    final number = _job.orderNumber;
    if (_job.status == JobStatus.assigned) return s['jobDetailsNew'];
    if (_job.status == JobStatus.inProgress) return s['activeOrderTitle'];
    if (number == null || !(_job.status == JobStatus.accepted || JobActiveSummary.covers(_job.status))) return s['jobDetails'];
    return s['orderNumberTitle'].replaceAll('{n}', number);
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.order, RealtimeTopics.payment},
    bookingId: _job.id,
    onRefresh: _refresh,
    child: _gone ? const JobGoneView() : _content(context),
  );

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    if (_justCompleted) {
      return CompletedJobScreen(job: _job, estimates: _estimates, api: widget.api);
    }
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final actions = _job.nextActions;
    final hasRejected = _estimates.any((e) => e.status == EstimateStatus.rejected);
    final bar = _job.status == JobStatus.cancelled
        ? const JobBackToOrdersButton()
        : actions.isEmpty && _message == null
        ? null
        : JobActionBar(job: _job, busy: _busy, message: _message, onAction: _confirmThenRun, onDecline: _confirmDecline, onSlide: _send);
    // The slide with its two text actions is tall: with large text or a short screen it scrolls with the content.
    final barScrolls =
        _job.status == JobStatus.accepted &&
        (MediaQuery.textScalerOf(context).scale(10) > 13 || MediaQuery.sizeOf(context).height < 560);
    return Scaffold(
      appBar: proSubAppBar(context, _title(s), backKey: const Key('job-back')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        children: [
          if (_job.status == JobStatus.cancelled) JobCancellationCard(job: _job),
          if (_job.status == JobStatus.accepted)
            JobAcceptedView(
              api: widget.api,
              job: _job,
              busy: _busy,
              onClient: _openClient,
              onCall: _callCustomer,
              onDirections: _openDirections,
              onReschedule: _requestReschedule,
              onProblem: _reportProblem,
            )
          else if (JobActiveSummary.covers(_job.status))
            JobActiveSummary(
              job: _job,
              estimates: _estimates,
              busy: _busy,
              onClient: _openClient,
              onCall: _callCustomer,
              onDirections: _openDirections,
              onEstimate: _openEstimate,
              sharing: LocationSharingCard(job: _job),
            )
          else ...[
            if (_job.status == JobStatus.assigned) ...[
              JobStatusBanner(status: _job.status, s: s, startedAt: _job.startedAt),
              const SizedBox(height: ZSpace.sm),
            ],
            if (_job.status == JobStatus.completed) ...[
              // Payment is what is still open on a finished job, so it comes before the details.
              JobPaymentCard(api: widget.api, job: _job),
              const SizedBox(height: ZSpace.sm),
            ],
            JobRefCard(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              // Ref 21: a fresh assignment is one single card (client/date/address/map/
              // description + in-card actions); other states keep the multi-card layout.
              child: _job.status == JobStatus.assigned
                  ? AssignedJobCard(
                      job: _job,
                      busy: _busy,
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
          ],
          if (_job.status != JobStatus.cancelled && _job.status != JobStatus.accepted)
            ClientPhotosCard(key: ValueKey('client-photos-${_job.id}'), api: widget.api, jobId: _job.id),
          if (_job.status != JobStatus.accepted)
            JobChatEntry(key: const ValueKey('job-chat-entry'), api: widget.api, job: _job),
          if (_job.status == JobStatus.assigned || _job.status == JobStatus.completed) JobProgress.of(_job, s),
          if (_job.status == JobStatus.inProgress) ...[const SizedBox(height: ZSpace.sm), _photosCard()],
          if (_priceStage || _estimates.isNotEmpty) ...[
            const SizedBox(height: ZSpace.md),
            Text(s['priceTitle'], style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            if (_estimates.isEmpty) Text(s['noEstimates'], style: t.bodyMedium?.copyWith(color: z.muted)),
            for (final e in _estimates) JobEstimateTile(
                estimate: e,
                onWithdraw: _busy ? null : () => _withdraw(e),
                onOpen: () => _openEstimate(e),
              ),
            if (_priceStage && !_hasOpen && hasRejected)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: Text(s['rejectedHint'], style: t.bodyMedium?.copyWith(color: z.danger)),
              ),
            if (_priceStage && !_hasOpen)
              OutlinedButton(
                key: const Key('propose-price'),
                onPressed: _busy ? null : _propose,
                child: Text(hasRejected ? s['newEstimateAfterReject'] : s['proposePrice']),
              ),
          ],
          if (_job.status == JobStatus.inProgress) ...[
            const SizedBox(height: ZSpace.md),
            JobReportCard(estimates: _estimates, photos: _photos),
          ],
          if (_job.status.index < JobStatus.completed.index) ...[
            const SizedBox(height: ZSpace.md),
            if (_job.status == JobStatus.accepted)
              BookingCalendarButton(title: _job.serviceTitle, start: _job.slot, end: _job.slotEnd),
            if (_job.status != JobStatus.accepted)
              JobSecondaryActions(status: _job.status, busy: _busy, onReschedule: _requestReschedule, onProblem: _reportProblem),
          ],
          if (_job.status.index >= JobStatus.arrived.index && _job.status != JobStatus.inProgress && (_job.status != JobStatus.cancelled || _photos.isNotEmpty)) ...[
            const SizedBox(height: ZSpace.md),
            _photosCard(),
          ],
          if (barScrolls) ?bar,
        ],
      ),
      bottomNavigationBar: barScrolls ? null : bar,
    );
  }
}
