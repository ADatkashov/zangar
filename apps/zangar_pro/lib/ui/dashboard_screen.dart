import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'availability_screen.dart';
import 'dashboard_notices.dart';
import 'dashboard_states.dart';
import 'dashboard_summary.dart';
import 'dashboard_today.dart';
import 'job_screen.dart';
import 'load_error_state.dart';
import 'restricted_state.dart';
import 'strings.dart';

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
  });
  final JobsApi api;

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

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  ProMe? _me;
  List<Job> _jobs = const [];
  int? _incomeToday;
  Object? _error;
  bool _loading = true;

  /// Ref 6: shown once when a waiting (not-linked) dashboard first loads successfully,
  /// i.e. the company link just became effective in this session.
  bool _justLinked = false;
  bool _reportedRestricted = false;
  bool _reportedFullScreen = false;

  /// Ref 14 banner is the in-app echo of a new-assignment notification: it needs an unread feed entry.
  bool _hasUnread = false;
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
    if (state == AppLifecycleState.resumed &&
        widget.autoRefreshInterval != null) {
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
    final wasWaiting =
        _error is JobsApiException && (_error as JobsApiException).notLinked;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final me = await widget.api.me();
      final jobs = await widget.api.list();
      final unread = await widget.api.notifications().then((f) => f.unread > 0, onError: (_) => false);
      final income = await _readIncomeToday(jobs);
      if (!mounted) return;
      _incomeToday = income;
      _hasUnread = unread;
      _reportRestricted(false);
      _reportFullScreen(wasWaiting); // the just-linked success page is full screen too
      setState(() {
        _me = me;
        _jobs = jobs;
        _loading = false;
        _error = null;
        if (wasWaiting) _justLinked = true;
      });
    } catch (e) {
      if (!mounted || silent) return;
      showRefreshFailed(context, e, _me);
      _reportRestricted(e is JobsApiException && e.restricted);
      _reportFullScreen(e is JobsApiException && (e.deactivated || e.notLinked));
      _error = e;
      setState(() => _loading = false);
    }
  }

  void _continueFromLinked() {
    _reportFullScreen(false);
    setState(() => _justLinked = false);
  }

  /// B13: accepts the pending company invitation with this account's verified phone, then reloads.
  /// When no invitation matches, the reload simply lands back on the waiting state.
  Future<void> _acceptInvite() async {
    try {
      await widget.api.acceptInvite();
    } catch (_) {
      // no invitation (or identity unavailable): stay on the waiting state after reload
    }
    if (mounted) _load();
  }

  Future<void> _open(Job job) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobScreen(job: job, api: widget.api),
      ),
    );
    if (mounted) _load();
  }

  /// Ref 13 is a state page of its own: no greeting, break bar or counters, only the unavailable block.
  Widget _unavailablePage(Strings s) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('dashboard-unavailable'),
        padding: const EdgeInsets.fromLTRB(24, 36, 24, ZSpace.md),
        children: [
          DashboardUnavailableBlock(
            s: s,
            onBecomeAvailable: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                final updated = await widget.api.setAvailability(true);
                if (mounted) setState(() => _me = updated);
              } catch (_) {
                messenger.showSnackBar(
                  SnackBar(content: Text(s['availabilityFailed'])),
                );
              }
            },
          ),
        ],
      ),
    );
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
    final s = Strings.of(context);
    if (_loading && _me == null && _error == null) {
      return const DashboardLoadingSkeleton();
    }
    final e = _error;
    if (e != null && _me == null) {
      if (e is JobsApiException && e.offline) {
        return DashboardOfflineState(onRetry: _load);
      }
      if (e is JobsApiException && e.deactivated) {
        return DashboardDeactivatedState(api: widget.api);
      }
      if (e is JobsApiException && e.notLinked) {
        return DashboardWaitingState(
          api: widget.api,
          onAcceptInvite: _acceptInvite,
        );
      }
      if (e is JobsApiException && e.restricted) {
        return RestrictedState(api: widget.api, onRetry: _load);
      }
      return DashboardErrorState(error: e, onRetry: _load);
    }
    if (_justLinked && _me != null) {
      return DashboardLinkedSuccess(
        me: _me!,
        onContinue: _continueFromLinked,
      );
    }
    final me = _me!;
    final day = DashboardDay.from(_jobs, CityTime.now());
    final fresh = day.fresh;
    final detailed = _hasUnread && fresh.isNotEmpty;
    final next = day.next;
    if (!me.available) return _unavailablePage(s);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, ZSpace.md),
        children: [
          AvailabilityCard(
            api: widget.api,
            initialAvailable: me.available,
            caption: Text(
              '${me.name} · ${me.specialtyFor(s.lang) ?? me.partnerName}',
              key: const Key('dashboard-greeting'),
            ),
            onChanged: (updated) {
              if (mounted) setState(() => _me = updated);
            },
            onOpenSettings: () => _openAvailability(me),
          ),
          // Ref 14 banner: an assigned order awaits acceptance and the feed has an unread entry (quiet state = ref 10).
          if (detailed) ...[
            const SizedBox(height: ZSpace.md),
            DashboardNewJobBanner(
              key: const Key('new-job-banner'),
              title: s['newJobBanner'],
              body: s['newJobBannerBody'],
              onOpen: () => _open(fresh.first),
            ),
          ],
          DashboardToday(day: day, income: _incomeToday),
          DashboardCurrentWork(
            jobs: detailed ? [fresh.first] : next.take(3).toList(),
            detailed: detailed,
            onViewAll: widget.openJobs,
            onOpen: _open,
          ),
        ],
      ),
    );
  }

  Future<void> _openAvailability(ProMe me) async {
    final updated = await Navigator.of(context).push<ProMe>(
      MaterialPageRoute(
        builder: (_) => AvailabilityScreen(api: widget.api, initialAvailable: me.available),
      ),
    );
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
