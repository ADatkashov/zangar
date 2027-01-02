import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../beauty/domain_switch.dart';
import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'availability_screen.dart';
import 'dashboard_states.dart';
import 'dashboard_summary.dart';
import 'job_map_screen.dart';
import 'job_call_dialog.dart';
import 'job_chat.dart';
import 'job_work_rows.dart';
import 'job_decline_screen.dart';
import 'job_screen.dart';
import 'load_error_state.dart';
import 'location_sharing_scope.dart';
import 'pro_v31.dart';
import 'restricted_state.dart';
import 'strings.dart';
import 'today_view.dart';

/// Home tab (reference 10): title, master identity, the availability card, today's summary
/// and the next job — all from the server.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.api,
    this.openJobs,
    this.autoRefreshInterval,
    this.onRestrictedChanged,
    this.onFullScreenChanged,
    this.onSignOut,
  });
  final JobsApi api;

  /// The way out of an account state; null in test hosts.
  final VoidCallback? onSignOut;

  /// Reports the ref-8 restricted state so the shell can replace the tab chrome with the
  /// full-screen restricted state; null in test hosts (the dashboard renders it inline).
  final ValueChanged<bool>? onRestrictedChanged;

  /// Waiting-for-link and deactivated accounts show a full-screen account page: the shell hides its bars.
  final ValueChanged<bool>? onFullScreenChanged;

  /// Switches the shell to the Orders tab («Смотреть все»); null hides the link (test hosts).
  final VoidCallback? openJobs;

  /// Interim instead of push: silent reload on this interval + on app resume when the
  /// entrypoint sets it. Null (tests) = manual pull-to-refresh only.
  final Duration? autoRefreshInterval;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with WidgetsBindingObserver {
  ProMe? _me;
  List<Job> _jobs = const [];
  int? _incomeToday;
  Object? _error;
  bool _loading = true;

  /// Ref 6: shown once when a waiting (not-linked) dashboard first loads successfully,
  /// i.e. the company link just became effective in this session.
  bool _justLinked = false;
  bool _checkedLink = false;
  bool _reportedRestricted = false;
  bool _reportedFullScreen = false;

  /// Photo counts of the current job; null while unknown (never shown as zero).
  TodayPhotos _photos = const TodayPhotos();

  /// One step request at a time.
  bool _stepping = false;
  bool _calling = false;

  /// Only the newest reload is applied: an older answer must not undo a step that was just made.
  int _generation = 0;
  Timer? _autoTimer;

  void _reportRestricted(bool value) {
    if (!mounted || _reportedRestricted == value) return;
    _reportedRestricted = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onRestrictedChanged?.call(value);
    });
  }

  void _reportFullScreen(bool value) {
    if (!mounted || _reportedFullScreen == value) return;
    _reportedFullScreen = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFullScreenChanged?.call(value);
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final interval = widget.autoRefreshInterval;
    if (interval != null && interval > Duration.zero) {
      _autoTimer = Timer.periodic(interval, (_) => _silentLoad());
    }
    _load();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.autoRefreshInterval != null) {
      _silentLoad();
    }
  }

  /// Timer/resume reload: data stays visible; a failure keeps the current dashboard.
  void _silentLoad() {
    if (_me == null || _loading) return;
    _load(silent: true);
  }

  /// A signal also recovers a dashboard that has no data yet (the company link has just appeared).
  Future<void> _onSignal() async {
    if (!_loading) await _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
    final wasWaiting = _error is JobsApiException && (_error as JobsApiException).notLinked;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final generation = ++_generation;
    try {
      final me = await widget.api.me();
      final jobs = await widget.api.list();
      final income = await _readIncomeToday(jobs);
      final photos = await _readPhotos(jobs);
      if (!mounted) return;
      if (generation != _generation) return _superseded(silent);
      _incomeToday = income;
      _photos = photos;
      _reportRestricted(false);
      // The just-linked success page is full screen too, and a second reload must not bring the navigation back under it.
      if (wasWaiting) _justLinked = true;
      _reportFullScreen(_justLinked);
      setState(() {
        _me = me;
        _jobs = jobs;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || silent) return;
      if (generation != _generation) return _superseded(silent);
      showRefreshFailed(context, e, _me);
      _reportRestricted(e is JobsApiException && e.restricted);
      _reportFullScreen(e is JobsApiException && (e.deactivated || e.notLinked));
      _error = e;
      setState(() => _loading = false);
    }
  }

  /// A newer reload replaced this one: its answer is dropped, but a visible load must not stay «loading» for ever.
  void _superseded(bool silent) {
    if (!silent) setState(() => _loading = false);
  }

  void _continueFromLinked() {
    _reportFullScreen(false);
    setState(() => _justLinked = false);
  }

  /// «Check again»: accepts a pending company invitation with this account's verified phone (B13), then reloads.
  /// When no invitation matches, the reload simply lands back on the waiting state.
  Future<void> _checkLink() async {
    try {
      await widget.api.acceptInvite();
    } catch (_) {
      // no invitation (or identity unavailable): the reload lands on «account not linked»
    }
    _checkedLink = true;
    if (mounted) _load();
  }

  Future<void> _open(Job job, {JobAction? action}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobScreen(job: job, api: widget.api, initialAction: action),
      ),
    );
    if (mounted) _load(silent: true);
  }

  Future<TodayPhotos> _readPhotos(List<Job> jobs) async {
    final now = CityTime.now();
    final focus = TodayFocus.from(DashboardDay.from(jobs, now), now);
    final job = focus.current ?? focus.fresh;
    if (job == null) return const TodayPhotos();
    final id = job.id;
    final client = await problemPhotosOf(widget.api)
        ?.problemPhotos(job.id)
        .then<int?>((ids) => ids.length, onError: (_) => null);
    if (job.status.index < JobStatus.arrived.index) return TodayPhotos(jobId: id, client: client);
    try {
      final done = (await widget.api.photos(job.id)).where((p) => p.status == PhotoStatus.uploaded);
      return TodayPhotos(
        jobId: id,
        client: client,
        before: done.where((p) => p.kind == PhotoKind.before).length,
        after: done.where((p) => p.kind == PhotoKind.after).length,
      );
    } on Object {
      return TodayPhotos(jobId: id, client: client);
    }
  }

  /// Slide actions of the Today screen. Completing goes through the final report of the job screen; the other
  /// steps are sent here and the server's answer replaces the job.
  Future<void> _step(Job job, JobAction action) async {
    if (_stepping) return;
    if (action == JobAction.complete) return _open(job, action: action);
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final sharing = LocationSharingScope.read(context);
    setState(() => _stepping = true);
    try {
      final result = await widget.api.act(job.id, action);
      ZHaptics.success();
      if (result is Job) {
        await sharing?.observe(result);
        if (mounted) setState(() => _jobs = [for (final j in _jobs) j.id == result.id ? result : j]);
        if (action == JobAction.accept) messenger.showSnackBar(SnackBar(content: Text(s['todayAccepted'])));
      }
    } on JobsApiException catch (e) {
      final key = e.priceMessageKey ?? (e.invalidState || e.notFound ? 'actionStale' : 'actionFailed');
      messenger.showSnackBar(SnackBar(content: Text(s[key])));
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(s['actionFailed'])));
    }
    await _load(silent: true);
    if (mounted) setState(() => _stepping = false);
  }

  Future<void> _decline(Job job) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => JobDeclineScreen(api: widget.api, job: job),
      ),
    );
    if (!mounted || result == null) return;
    messenger.showSnackBar(SnackBar(content: Text(s[result is JobsApiException ? 'actionFailed' : 'handedBack'])));
    await _load(silent: true);
  }

  Future<void> _call(Job job) async {
    if (_calling) return;
    _calling = true;
    final session = await widget.api.requestCall(job.id).then<CallSession?>((v) => v, onError: (_) => null);
    _calling = false;
    // Not over a screen the specialist has opened in the meantime.
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) await showJobCallDialog(context, session);
  }

  void _chat(ChatServices chat, Job job) => Navigator.of(context)
      .push(ChatScreen.route(services: chat, bookingId: job.id, loadHeader: jobChatHeaderLoader(widget.api, job.id)));

  Future<void> _setAvailable() async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final updated = await widget.api.setAvailability(true);
      if (mounted) setState(() => _me = updated);
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(s['availabilityFailed'])));
    }
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {
      RealtimeTopics.order,
      RealtimeTopics.availability,
      RealtimeTopics.notification,
      RealtimeTopics.membership,
    },
    onRefresh: _onSignal,
    child: _content(context),
  );

  Widget _content(BuildContext context) {
    if (_loading && _me == null && _error == null) {
      return _withDomain(const DashboardLoadingSkeleton());
    }
    final e = _error;
    if (e != null && _me == null) {
      if (e is JobsApiException && e.offline) {
        return _withDomain(DashboardOfflineState(onRetry: _load));
      }
      if (e is JobsApiException && e.deactivated) {
        return DashboardDeactivatedState(api: widget.api, onSignOut: widget.onSignOut);
      }
      if (e is JobsApiException && e.notLinked) {
        return DashboardWaitingState(
          api: widget.api,
          checked: _checkedLink,
          onCheckAgain: _checkLink,
          onSignOut: widget.onSignOut,
        );
      }
      if (e is JobsApiException && e.restricted) {
        return RestrictedState(api: widget.api, onRetry: _load, onSignOut: widget.onSignOut);
      }
      return _withDomain(DashboardErrorState(error: e, onRetry: _load));
    }
    if (_justLinked && _me != null) {
      return DashboardLinkedSuccess(me: _me!, onContinue: _continueFromLinked);
    }
    final me = _me!;
    final now = CityTime.now();
    final day = DashboardDay.from(_jobs, now);
    final chat = ChatScope.maybeOf(context);
    return TodayView(
      me: me,
      day: day,
      focus: TodayFocus.from(day, now),
      photos: _photos,
      income: _incomeToday,
      busy: _stepping,
      availability: AvailabilityCard(
        compact: true,
        api: widget.api,
        initialAvailable: me.available,
        onChanged: (updated) {
          if (mounted) setState(() => _me = updated);
        },
        onOpenSettings: () => _openAvailability(me),
      ),
      actions: TodayActions(
        refresh: _load,
        open: _open,
        step: _step,
        decline: _decline,
        call: _call,
        chat: chat == null ? null : (job) => _chat(chat, job),
        route: (job) => openRouteScreen(context, job),
        becomeAvailable: _setAvailable,
        openOrders: widget.openJobs,
        stages: (job, reread) => StagesRow(key: ValueKey('today-stages-${job.id}'), api: widget.api, job: job, reread: reread),
      ),
    );
  }

  /// States without the availability row still offer the other domain. Account states have it in the shell's footer.
  Widget _withDomain(Widget child) => Column(
    children: [
      const Align(
        alignment: AlignmentDirectional.centerStart,
        child: ProV31(child: ProDomainChip(padding: EdgeInsets.fromLTRB(20, 4, 20, 4))),
      ),
      Expanded(child: child),
    ],
  );

  Future<void> _openAvailability(ProMe me) async {
    final updated = await openAvailability(context, api: widget.api, available: me.available);
    if (updated != null && mounted) setState(() => _me = updated);
  }

  /// Confirmed direct payments of today's completed orders; null when it could not be read.
  Future<int?> _readIncomeToday(List<Job> jobs) async {
    final payments = jobPaymentsOf(widget.api);
    if (payments == null) return null;
    final now = CityTime.now();
    final done = jobs.where(
      (j) =>
          j.status == JobStatus.completed &&
          j.slot.year == now.year &&
          j.slot.month == now.month &&
          j.slot.day == now.day,
    );
    try {
      final answers = await Future.wait([for (final j in done) payments.payment(j.id)]);
      var total = 0;
      for (final a in answers) {
        final p = a.payment;
        if (p != null && p.status == PaymentStatus.succeeded) total += p.amountTenge - p.refundedTenge;
      }
      return total;
    } on Object {
      return null;
    }
  }
}
