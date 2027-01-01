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
import 'job_maps.dart';
import 'job_report_view.dart';
import 'job_client_screen.dart';
import 'job_work_rows.dart';
import 'assigned_job_view.dart';
import 'client_photos_card.dart';
import 'completed_job_screen.dart';
import 'job_screen_cards.dart';
import 'job_completion_screen.dart';
import 'job_decline_screen.dart';
import 'job_cancellation_card.dart';
import 'job_estimates_section.dart';
import 'job_accepted_view.dart';
import 'job_action_bar.dart';
import 'estimate_detail_live.dart';
import 'estimate_detail_screen.dart' show confirmWithdrawEstimate;
import 'job_call_dialog.dart';
import 'job_chat.dart';
import 'job_gone_view.dart';
import 'job_snapshot.dart';
import 'location_sharing_card.dart';
import 'location_sharing_scope.dart';
import 'today_widgets.dart';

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

  /// Bumped on every state change, so that the price screen opened above follows it.
  final _changes = ValueNotifier<int>(0);
  List<Estimate> _estimates = const [];
  List<JobPhoto> _photos = const [];

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _changes.value++;
  }

  @override
  void dispose() {
    _changes.dispose();
    super.dispose();
  }

  bool get _priceStage => _job.status == JobStatus.arrived || _job.status == JobStatus.inProgress;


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

  /// «Цена и доп. работы»: the estimates, their withdrawal and a new proposal.
  Future<void> _openPrice() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ListenableBuilder(
        listenable: _changes,
        builder: (context, _) => Scaffold(
          appBar: proSubAppBar(context, Strings.of(context)['priceTitle'], centered: true),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              _estimatesSection(titled: false),
              if (_message != null)
                Text(_message!, key: const Key('job-price-message'), style: TextStyle(color: ZangarColors.of(context).danger)),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _workRows(Strings s) => [
    TodayRow(
      key: const Key('job-price'),
      icon: Icons.receipt_long_outlined,
      title: s['priceTitle'],
      subtitle: priceRowSubtitle(s, _estimates),
      onTap: _openPrice,
    ),
    JobPhotosRow(photos: _photos, onOpen: _openPhotoKind),
    StagesRow(api: widget.api, job: _job),
  ];

  Future<String?> _thumbUrl(String photoId) =>
      widget.api.photoViewUrl(_job.id, photoId).then<String?>((url) => url, onError: (_) => null);

  /// Opens the before/after photos; the counts are read again on return.
  Future<void> _openPhotoKind(PhotoKind kind) async {
    await openPhotoKindScreen(context, job: _job, kind: kind, api: widget.api, picker: _picker, uploader: _uploader);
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
    if (e.priceMessageKey case final key?) {
      _loadEstimates();
      setState(() {
        _busy = false;
        _message = s[key];
      });
      return;
    }
    if (e.invalidState || e.notFound) {
      // someone else changed the job (business reassigned or cancelled it): reload the truth
      try {
        final fresh = (await widget.api.list()).where((j) => j.id == _job.id);
        if (!mounted) return;
        if (fresh.isEmpty) {
          // Not a bare pop: the specialist may have opened another screen while the request was on its way.
          setState(() => _busy = false);
          _leave();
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
        builder: (_) => EstimateEditorScreen(api: widget.api, jobId: _job.id, initialTitle: _job.serviceTitle),
      ),
    );
    if (sent != true) return;
    if (mounted) setState(() => _message = null); // a refusal about the missing price no longer holds
    await _loadEstimates();
  }

  /// The steps that open a screen of their own: decline (reason) and completion (review). The other steps are slid.
  Future<void> _confirmThenRun(JobAction action) async {
    if (action == JobAction.decline) {
      await _confirmDecline();
      return;
    }
    if (action == JobAction.complete) {
      setState(() => _busy = true); // a second tap must not stack a second review
      await _loadEstimates(); // the review shows the server's estimate/photo truth
      if (!mounted) return;
      setState(() => _busy = false);
      final result = await Navigator.of(context).push<Object>(
        MaterialPageRoute<Object>(
          builder: (_) => JobCompletionScreen(
            api: widget.api,
            job: _job,
            estimates: _estimates,
            photos: _photos,
            onPropose: _propose,
            onOpen: _openEstimate,
            onWithdraw: _withdraw,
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
  }

  /// A slid step is its own confirmation: it is sent at once, the server's answer replaces the job.
  Future<void> _send(JobAction action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await widget.api.act(_job.id, action).then<Object?>((v) => v, onError: (Object e) => e);
    if (!mounted) return;
    if (result is JobsApiException) return _handleActionError(result);
    final done = result is Job || result is JobHandedBack;
    if (done) _applyActionResult(result!, action);
    setState(() {
      _busy = false;
      if (!done) _message = Strings.of(context)['actionFailed'];
    });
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

  Future<void> _openEstimate(Estimate e) {
    return Navigator.of(context).push(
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

  Widget _estimatesSection({bool titled = true}) => JobEstimatesSection(
      titled: titled,
      estimates: _estimates,
      priceStage: _priceStage,
      busy: _busy,
      onWithdraw: (e) async {
        if (await confirmWithdrawEstimate(context)) await _withdraw(e);
      },
      onOpen: _openEstimate,
      onPropose: _propose,
    );

  bool get _beforeWork =>
      _job.status == JobStatus.accepted || _job.status == JobStatus.enRoute || _job.status == JobStatus.arrived;

  String _title(Strings s) {
    final number = _job.orderNumber;
    if (_job.status == JobStatus.assigned && number == null) return s['jobDetailsNew'];
    if (number == null) return s['jobDetails'];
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
      return CompletedJobScreen(job: _job, api: widget.api);
    }
    final bar = jobBottomBar(
      job: _job,
      busy: _busy,
      message: _message,
      onAction: _confirmThenRun,
      onDecline: _confirmDecline,
      onSlide: _send,
    );
    final barScrolls = footScrolls(context);
    final inWork = _job.status == JobStatus.inProgress;
    return Scaffold(
      appBar: proSubAppBar(context, _title(s), backKey: const Key('job-back'), centered: true),
      body: ListView(
        padding: EdgeInsets.fromLTRB(inWork ? 20 : ZSpace.md, 0, inWork ? 20 : ZSpace.md, ZSpace.md),
        children: [
          if (_job.status == JobStatus.cancelled)
            JobCancelledView(job: _job)
          else if (_beforeWork || inWork)
            JobAcceptedView(
              api: widget.api,
              job: _job,
              busy: _busy,
              onClient: _openClient,
              onCall: _callCustomer,
              onDirections: _openDirections,
              onReschedule: _requestReschedule,
              onProblem: _reportProblem,
              sharing: _job.status == JobStatus.enRoute ? LocationSharingCard(job: _job) : null,
              workPhotos: _job.status == JobStatus.arrived ? JobPhotosRow(photos: _photos, onOpen: _openPhotoKind) : null,
              workRows: inWork ? _workRows(s) : const [],
            )
          else if (_job.status == JobStatus.assigned)
            AssignedJobView(
              job: _job,
              photos: ClientPhotosCard(key: ValueKey('client-photos-${_job.id}'), api: widget.api, jobId: _job.id),
              onDirections: _openDirections,
              onCall: _callCustomer,
            )
          else
            JobReportView(
              api: widget.api,
              job: _job,
              photos: _photos,
              onOpen: _openPhotoKind,
              estimates: _estimates.isEmpty ? null : _estimatesSection(),
            ),
          if (_job.status == JobStatus.completed)
            ClientPhotosCard(key: ValueKey('client-photos-${_job.id}'), api: widget.api, jobId: _job.id),
          if (_job.status == JobStatus.assigned || _job.status == JobStatus.cancelled)
            JobChatEntry(key: const ValueKey('job-chat-entry'), api: widget.api, job: _job),
          if (_job.status != JobStatus.completed && !inWork && (_priceStage || _estimates.isNotEmpty)) _estimatesSection(),
          if (_job.status == JobStatus.accepted) ...[
            const SizedBox(height: ZSpace.md),
            BookingCalendarButton(title: _job.serviceTitle, start: _job.slot, end: _job.slotEnd),
          ],
          if (_job.status == JobStatus.assigned) ...[
            const SizedBox(height: ZSpace.md),
            JobSecondaryActions(status: _job.status, busy: _busy, onReschedule: _requestReschedule, onProblem: _reportProblem),
          ],
          // A cancelled order keeps what was photographed, read only.
          if (_job.status == JobStatus.cancelled && _photos.isNotEmpty) ...[
            const SizedBox(height: ZSpace.md),
            JobPhotosCard(photos: _photos, onOpen: _openPhotoKind, thumbnail: _thumbUrl),
          ],
          if (barScrolls) ?bar,
        ],
      ),
      bottomNavigationBar: barScrolls ? null : bar,
    );
  }
}
