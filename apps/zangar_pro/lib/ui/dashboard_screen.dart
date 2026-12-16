import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'availability_screen.dart';
import 'job_screen.dart';
import 'restricted_state.dart';
import 'job_card.dart' show relativeDay;
import 'jobs_screen.dart' show kindOf, statusLabel;
import 'pro_chrome.dart';
import 'strings.dart';
import 'support_screen.dart';

/// Home tab (reference 10): title, master identity, the availability card, today's summary
/// and the next job — all from the server.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.api,
    this.openJobs,
    this.autoRefreshInterval,
    this.onRestrictedChanged,
  });
  final JobsApi api;

  /// Reports the ref-8 restricted state so the shell can replace the tab chrome with the
  /// full-screen restricted state; null in test hosts (the dashboard renders it inline).
  final ValueChanged<bool>? onRestrictedChanged;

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
  Timer? _autoTimer;

  void _reportRestricted(bool value) {
    if (!mounted || _reportedRestricted == value) return;
    _reportedRestricted = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onRestrictedChanged?.call(value);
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

  Future<void> _load({bool silent = false}) async {
    final wasWaiting =
        _error is JobsApiException &&
        (_error as JobsApiException).notLinked;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final me = await widget.api.me();
      final jobs = await widget.api.list();
      if (!mounted) return;
      _reportRestricted(false);
      setState(() {
        _me = me;
        _jobs = jobs;
        _loading = false;
        _error = null;
        if (wasWaiting) _justLinked = true;
      });
    } catch (e) {
      if (!mounted || silent) return;
      _reportRestricted(e is JobsApiException && e.restricted);
      setState(() {
        _error = e;
        _loading = false;
      });
    }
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

  /// Ref 6: the just-linked success screen (handshake medallion, company card, continue).
  /// The mock's «Проверенная компания» row is omitted: ProMe carries no company-verification
  /// field, so the card shows the connected company name only.
  Widget _linkedSuccess(Strings s, ProMe me) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ProCenteredState(
      key: const Key('linked-success'),
      illustration: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 190,
            height: 170,
            decoration: BoxDecoration(
              color: z.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
          ),
          Icon(Icons.handshake_outlined, color: z.primary, size: 92),
          Positioned(
            top: -6,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: z.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, color: Colors.white, size: 26),
            ),
          ),
        ],
      ),
      title: s['linkedTitle'],
      message: s['linkedBody'],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZCard(
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.apartment_outlined,
                    color: z.primary,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        me.partnerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: z.primary,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              s['companyConnected'],
                              style: t.bodyMedium?.copyWith(color: z.muted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton.icon(
            key: const Key('linked-continue'),
            onPressed: () => setState(() => _justLinked = false),
            icon: const Icon(Icons.arrow_forward, size: 20),
            label: Text(s['linkedContinue']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// «Мои заказы сегодня» + «Смотреть все». Below 360dp the link drops under the title so
  /// 320dp/200% text cannot squeeze the title narrower than its first word.
  Widget _summaryHeader(BuildContext context, Strings s, TextStyle? style) {
    final title = Text(
      s['myJobsToday'],
      style: style?.copyWith(fontWeight: FontWeight.w700),
    );
    if (widget.openJobs == null) return title;
    final link = TextButton(
      key: const Key('summary-view-all'),
      onPressed: widget.openJobs,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              s['viewAll'],
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          const Icon(Icons.chevron_right, size: 22),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 360) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, link],
          );
        }
        return Row(
          children: [
            Expanded(child: title),
            link,
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (_loading && _me == null && _error == null) {
      // Ref 88: hero block, four stat tiles, then list rows (square + bars).
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          const ZSkeleton(height: 150),
          const SizedBox(height: ZSpace.md),
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                Expanded(
                  child: Column(
                    children: [
                      const ZSkeleton(height: 84),
                      const SizedBox(height: 6),
                      const ZSkeleton(width: 56, height: 12),
                    ],
                  ),
                ),
                if (i < 3) const SizedBox(width: ZSpace.sm),
              ],
            ],
          ),
          const SizedBox(height: ZSpace.md),
          for (var i = 0; i < 3; i++) ...[
            Row(
              children: [
                const ZSkeleton(width: 64, height: 64),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ZSkeleton(width: i == 0 ? 170 : 130, height: 16),
                      const SizedBox(height: ZSpace.sm),
                      const ZSkeleton(width: 100, height: 14),
                      const SizedBox(height: ZSpace.sm),
                      const ZSkeleton(width: 64, height: 14),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.md),
          ],
        ],
      );
    }
    final e = _error;
    if (e != null && _me == null) {
      if (e is JobsApiException && e.offline) {
        return ProCenteredState(
          key: const Key('dashboard-offline'),
          illustration: const ProOfflineIllustration(),
          title: s['offlineTitle'],
          message: s['offlineBody'],
          child: FilledButton.icon(
            key: const Key('dashboard-offline-retry'),
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 20),
            label: Text(s['retry']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        );
      }
      if (e is JobsApiException && e.deactivated) {
        final z = ZangarColors.of(context);
        return ProCenteredState(
          key: const Key('account-deactivated'),
          illustration: const ProDeactivatedIllustration(),
          title: s['deactivatedTitle'],
          message: s['deactivatedBody'],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ProPalette.tile(
                    Theme.of(context).brightness == Brightness.dark,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: z.primary, size: 24),
                    const SizedBox(width: 12),
                    Expanded(child: Text(s['deactivatedInfo'])),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.md),
              FilledButton.icon(
                key: const Key('account-deactivated-support'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SupportScreen(api: widget.api),
                  ),
                ),
                icon: const Icon(Icons.support_agent_outlined, size: 20),
                label: Text(s['supportContactLink']),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        );
      }
      if (e is JobsApiException && e.notLinked) {
        final z = ZangarColors.of(context);
        final dark = Theme.of(context).brightness == Brightness.dark;
        return ProCenteredState(
          key: const Key('account-waiting'),
          illustration: const ProWaitingIllustration(),
          title: s['waitingLinkTitle'],
          message: s['waitingLinkBody'],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: CustomPaint(painter: _WaitingArcPainter()),
                ),
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                s['waitingLinkNote'],
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: z.muted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: ZSpace.md),
              // The B13 invite accept stays reachable above the support plate
              // (the mock shows only the passive spinner state).
              FilledButton(
                key: const Key('account-waiting-accept'),
                onPressed: _acceptInvite,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(s['acceptInvite']),
              ),
              const SizedBox(height: ZSpace.md),
              GestureDetector(
                key: const Key('account-waiting-support'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SupportScreen(api: widget.api),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.support_agent_outlined,
                        color: z.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s['supportHelpTitle'],
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: z.ink,
                              ),
                            ),
                            Text(
                              s['supportContactLink'],
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: z.primary,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: z.muted, size: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }
      if (e is JobsApiException && e.restricted) {
        return RestrictedState(api: widget.api, onRetry: _load);
      }
      return ZErrorState(
        key: const Key('dashboard-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    if (_justLinked && _me != null) return _linkedSuccess(s, _me!);
    final me = _me!;
    final now = DateTime.now();
    bool sameDay(DateTime a) =>
        a.year == now.year && a.month == now.month && a.day == now.day;
    final today = _jobs.where((j) => sameDay(j.slot)).toList();
    final assignedToday = today
        .where((j) => j.status == JobStatus.assigned)
        .length;
    final inWorkToday = today
        .where(
          (j) =>
              j.status == JobStatus.accepted ||
              j.status == JobStatus.enRoute ||
              j.status == JobStatus.arrived ||
              j.status == JobStatus.inProgress,
        )
        .length;
    final doneToday = today
        .where((j) => j.status == JobStatus.completed)
        .length;
    final fresh = _jobs.where((j) => j.status == JobStatus.assigned).toList()
      ..sort((a, b) => a.slot.compareTo(b.slot));
    final next =
        _jobs
            .where(
              (j) =>
                  j.status != JobStatus.completed &&
                  j.status != JobStatus.cancelled,
            )
            .toList()
          ..sort((a, b) => a.slot.compareTo(b.slot));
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
                  builder: (_) => AvailabilityScreen(api: widget.api, initialAvailable: me.available),
                ),
              );
              if (updated != null && mounted) setState(() => _me = updated);
            },
          ),
          if (!me.available) ...[
            const SizedBox(height: 18),
            _UnavailableBlock(
              s: s,
              onBecomeAvailable: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final updated = await widget.api.setAvailability(true);
                  if (mounted) setState(() => _me = updated);
                } catch (_) {
                  messenger.showSnackBar(SnackBar(content: Text(s['availabilityFailed'])));
                }
              },
            ),
          ],
          // Ref 14 banner only for a new order that is not already the highlighted next job below.
          if (fresh.isNotEmpty) ...[
            const SizedBox(height: ZSpace.md),
            _NewJobBanner(
              key: const Key('new-job-banner'),
              title: s['newJobBanner'],
              body: s['newJobBannerBody'],
              onOpen: () => _open(fresh.first),
            ),
          ],
          const SizedBox(height: 7),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: _summaryHeader(
              context,
              s,
              heading.copyWith(fontSize: 22, height: 1.2),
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
                    child: _SummaryTile(
                      key: const Key('summary-assigned'),
                      icon: Icons.calendar_today_outlined,
                      plainIcon: true,
                      value: assignedToday,
                      label: s['assignedCount'],
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    flex: 145,
                    child: _SummaryTile(
                      key: const Key('summary-inwork'),
                      icon: Icons.play_arrow_rounded,
                      value: inWorkToday,
                      label: s['inWorkCount'],
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    flex: 150,
                    child: _SummaryTile(
                      key: const Key('summary-done'),
                      icon: Icons.check_rounded,
                      value: doneToday,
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
            _NextJobCard(
              key: const Key('next-job-card'),
              job: next.first,
              s: s,
              onOpen: () => _open(next.first),
            ),
        ],
      ),
    );
  }
}

/// Ref 14 banner: emerald gradient card with a bell, white text and the order below it.
class _NewJobBanner extends StatelessWidget {
  const _NewJobBanner({super.key, required this.title, required this.body, required this.onOpen});
  final String title;
  final String body;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      color: Colors.transparent,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF16C69F), Color(0xFF05A172), Color(0xFF027150)],
            stops: [0, 0.4, 1],
          ),
        ),
        child: InkWell(
          key: const Key('new-job-open'),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 54),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontFamily: 'Manrope', fontSize: 25, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2),
                      ),
                      const SizedBox(height: 3),
                      Text(body, style: TextStyle(fontSize: 14.5, height: 1.3, color: Colors.white.withValues(alpha: 0.92))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ref 13: the unavailable state - title, calendar-with-minus illustration, amber notice, «Стать доступным».
class _UnavailableBlock extends StatelessWidget {
  const _UnavailableBlock({required this.s, required this.onBecomeAvailable});
  final Strings s;
  final VoidCallback onBecomeAvailable;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      key: const Key('unavailable-block'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s['unavailTitle'], style: TextStyle(fontFamily: 'Manrope', fontSize: 28, fontWeight: FontWeight.w800, color: z.ink, height: 1.2)),
        const SizedBox(height: 4),
        Text(s['availableOff'], style: TextStyle(fontSize: 17, color: z.muted, height: 1.3)),
        const SizedBox(height: 16),
        Center(child: ProCalendarIllustration(available: false, size: 190)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF3A2F1B) : const Color(0xFFFFEFD2),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.remove_circle_outline, size: 44, color: Color(0xFFE59B1F)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['unavailCardTitle'], style: TextStyle(fontFamily: 'Manrope', fontSize: 20, fontWeight: FontWeight.w800, color: z.ink, height: 1.2)),
                    const SizedBox(height: 4),
                    Text(s['unavailCardBody'], style: TextStyle(fontSize: 16, color: z.muted, height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 54,
          child: FilledButton.icon(
            key: const Key('become-available'),
            onPressed: onBecomeAvailable,
            icon: const Icon(Icons.play_arrow_outlined, size: 26),
            label: Text(s['becomeAvailable']),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF047857),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

/// «Ближайший заказ» card of ref 10: tool tile, title + soft status pill, address/time rows and a
/// full-width emerald button.
class _NextJobCard extends StatelessWidget {
  const _NextJobCard({
    super.key,
    required this.job,
    required this.s,
    required this.onOpen,
  });
  final Job job;
  final Strings s;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    if (job.status == JobStatus.assigned) return _AssignedCard(job: job, s: s, onOpen: onOpen);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final badge = job.status == JobStatus.assigned
        ? (z.primary, ProPalette.tile(dark))
        : switch (kindOf(job.status)) {
            ZStatusKind.success ||
            ZStatusKind.confirmed => (z.primary, ProPalette.tile(dark)),
            ZStatusKind.pending ||
            ZStatusKind.declined => (z.pending.fg, z.pending.bg),
            ZStatusKind.danger => (z.danger, z.card),
            ZStatusKind.neutral => (z.neutral.fg, z.neutral.bg),
          };
    final row = t.bodyLarge?.copyWith(fontSize: 15, height: 1.2, color: z.ink);
    Widget fact(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          Icon(icon, size: 20, color: z.muted),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: row,
            ),
          ),
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.3 : 0.07),
            blurRadius: 16,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.handyman_outlined,
                    color: z.primary,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            job.serviceTitle,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                              color: z.ink,
                              height: 1.2,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badge.$2,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              job.status == JobStatus.assigned
                                  ? s['sAssignedShort']
                                  : statusLabel(s, job.status),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: badge.$1,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                      fact(Icons.location_on_outlined, job.address),
                      fact(
                        Icons.schedule_outlined,
                        formatSlotRange(s.lang, job.slot, job.slotEnd),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 17),
          SizedBox(
            height: 46,
            child: FilledButton.icon(
              key: const Key('next-job-open'),
              onPressed: onOpen,
              icon: const Icon(Icons.near_me, size: 22),
              label: Text(
                s['openJob'],
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF028156),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.plainIcon = false,
  });
  final IconData icon;
  final int value;
  final String label;

  /// Calendar tile: bare outlined icon; the other two sit in a soft round badge (reference).
  final bool plainIcon;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      decoration: BoxDecoration(
        color: ProPalette.tile(dark),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (plainIcon)
                Icon(icon, color: z.primary, size: 24)
              else
                Container(
                  width: 31,
                  height: 31,
                  decoration: BoxDecoration(
                    color: dark
                        ? const Color(0xFF1F5B3F)
                        : const Color(0xFFC6EFD2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: z.primary, size: 20),
                ),
              const SizedBox(width: 12),
              Text(
                '$value',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: z.ink,
                  height: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14.5, height: 1.2, color: z.ink),
          ),
        ],
      ),
    );
  }
}

/// Ref 14: the highlighted assigned order - «Назначен вам» pill + number, tool tile + title, address/date/time rows,
/// [Принять заказ] (opens the order: the confirmation dialog lives there) and [Открыть детали].
class _AssignedCard extends StatelessWidget {
  const _AssignedCard({required this.job, required this.s, required this.onOpen});
  final Job job;
  final Strings s;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget fact(IconData icon, String text, {bool chevron = false}) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Icon(icon, size: 21, color: z.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, height: 1.25, color: z.ink))),
          if (chevron) Icon(Icons.chevron_right, size: 24, color: z.ink.withValues(alpha: 0.6)),
        ],
      ),
    );
    return Container(
      key: const Key('assigned-card'),
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.3 : 0.07), blurRadius: 16, offset: const Offset(0, 3))],
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(999)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.person_outline, size: 18, color: z.primary),
                      const SizedBox(width: 6),
                      Flexible(child: Text(s['assignedToYou'], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: z.primary))),
                    ],
                  ),
                ),
              ),
              if (job.orderNumber != null) ...[
                const SizedBox(width: 8),
                Text('№ ${job.orderNumber}', style: TextStyle(fontSize: 14.5, color: z.muted)),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.handyman_outlined, color: z.primary, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(job.serviceTitle, style: TextStyle(fontFamily: 'Manrope', fontSize: 20, fontWeight: FontWeight.w800, color: z.ink, height: 1.2))),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: z.outline),
          fact(Icons.location_on_outlined, job.address, chevron: true),
          fact(Icons.calendar_today_outlined, relativeDay(s, job.slot)),
          fact(Icons.schedule_outlined, formatTimeRange(job.slot, job.slotEnd)),
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              key: const Key('next-job-open'),
              onPressed: onOpen,
              icon: const Icon(Icons.check, size: 24),
              label: Text(s['accept']),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF028156),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 46,
            child: FilledButton(
              key: const Key('assigned-details'),
              onPressed: onOpen,
              style: FilledButton.styleFrom(
                backgroundColor: ProPalette.tile(dark),
                foregroundColor: z.ink,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(child: Text(s['openDetails'], maxLines: 1, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 22),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Static spinner arc of ref 5 (the mock shows a frozen arc; an animated indicator
/// would also never let pumpAndSettle-style hosts settle).
class _WaitingArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF047857);
    final rect = Offset.zero & size;
    canvas.drawArc(rect.deflate(3), -0.6, 4.4, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
