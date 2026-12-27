import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'availability_screen.dart';
import 'dashboard_cards.dart';
import 'dashboard_notices.dart';
import 'dashboard_states.dart';
import 'dashboard_summary.dart';
import 'job_screen.dart';
import 'load_error_state.dart';
import 'pro_chrome.dart';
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
      if (!mounted) return;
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
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final heading = TextStyle(
      fontFamily: 'Manrope',
      fontWeight: FontWeight.w800,
      color: z.ink,
    );
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, ZSpace.md),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(
              s['tabHome'],
              style: heading.copyWith(fontSize: 34, height: 1.2),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // No licensed/real photo exists for a master (no photo API, no fake people): neutral silhouette, same 97dp circle.
                Container(
                  width: MediaQuery.sizeOf(context).width < 360 ? 64 : 97,
                  height: MediaQuery.sizeOf(context).width < 360 ? 64 : 97,
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(shape: BoxShape.circle),
                  child: const ProAvatarSilhouette(),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s['greeting']},\n${me.name}!',
                        key: const Key('dashboard-greeting'),
                        style: heading.copyWith(
                          fontSize: 22.5,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        me.specialtyFor(s.lang) ?? me.partnerName,
                        style: t.bodyLarge?.copyWith(
                          color: z.muted,
                          fontSize: 18,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AvailabilityCard(
            api: widget.api,
            initialAvailable: me.available,
            onChanged: (updated) {
              if (mounted) setState(() => _me = updated);
            },
            onOpenSettings: () async {
              final updated = await Navigator.of(context).push<ProMe>(
                MaterialPageRoute(
                  builder: (_) => AvailabilityScreen(
                    api: widget.api,
                    initialAvailable: me.available,
                  ),
                ),
              );
              if (updated != null && mounted) setState(() => _me = updated);
            },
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
          if (detailed) ...[
            const SizedBox(height: 12),
            DashboardNextJobCard(
              key: const Key('next-job-card'),
              job: fresh.first,
              s: s,
              detailed: true,
              onOpen: () => _open(fresh.first),
            ),
          ] else ...[
            const SizedBox(height: 7),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: DashboardSummaryHeader(
                style: heading.copyWith(fontSize: 22, height: 1.2),
                onViewAll: widget.openJobs,
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 151,
                      child: DashboardSummaryTile(
                        key: const Key('summary-assigned'),
                        icon: Icons.calendar_today_outlined,
                        plainIcon: true,
                        value: day.assignedToday,
                        label: s['assignedCount'],
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      flex: 145,
                      child: DashboardSummaryTile(
                        key: const Key('summary-inwork'),
                        icon: Icons.play_arrow_rounded,
                        value: day.inWorkToday,
                        label: s['inWorkCount'],
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      flex: 150,
                      child: DashboardSummaryTile(
                        key: const Key('summary-done'),
                        icon: Icons.check_rounded,
                        value: day.doneToday,
                        label: s['doneTodayCount'],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                s['nextJob'],
                style: heading.copyWith(fontSize: 22, height: 1.2),
              ),
            ),
            const SizedBox(height: 13),
            if (next.isEmpty)
              ZCard(
                child: Text(
                  s['noJobsToday'],
                  style: t.bodyMedium?.copyWith(color: z.muted),
                ),
              )
            else
              DashboardNextJobCard(
                key: const Key('next-job-card'),
                job: next.first,
                s: s,
                detailed: false,
                onOpen: () => _open(next.first),
              ),
          ],
        ],
      ),
    );
  }
}
