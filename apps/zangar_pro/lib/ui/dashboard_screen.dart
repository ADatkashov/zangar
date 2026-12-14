import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'job_screen.dart';
import 'restricted_state.dart';
import 'jobs_screen.dart' show kindOf, statusLabel;
import 'strings.dart';

/// Home tab (reference 10): title, master identity, the availability card, today's summary
/// and the next job — all from the server.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.api, this.openJobs, this.autoRefreshInterval, this.onRestrictedChanged});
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

class _DashboardScreenState extends State<DashboardScreen> with WidgetsBindingObserver {
  ProMe? _me;
  List<Job> _jobs = const [];
  Object? _error;
  bool _loading = true;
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
    if (state == AppLifecycleState.resumed && widget.autoRefreshInterval != null) _silentLoad();
  }

  /// Timer/resume reload: data stays visible; a failure keeps the current dashboard.
  void _silentLoad() {
    if (_me == null || _loading) return;
    _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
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

  /// «Мои заказы сегодня» + «Смотреть все». Below 360dp the link drops under the title so
  /// 320dp/200% text cannot squeeze the title narrower than its first word.
  Widget _summaryHeader(BuildContext context, Strings s, TextStyle? style) {
    final title = Text(s['myJobsToday'], style: style?.copyWith(fontWeight: FontWeight.w700));
    if (widget.openJobs == null) return title;
    final link = TextButton(
      key: const Key('summary-view-all'),
      onPressed: widget.openJobs,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(s['viewAll'], maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis)),
          const Icon(Icons.chevron_right, size: 16),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 360) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, link]);
        }
        return Row(children: [Expanded(child: title), link]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (_loading && _me == null && _error == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: const [
          ZSkeleton(height: 96),
          SizedBox(height: ZSpace.md),
          ZSkeleton(height: 160),
        ],
      );
    }
    final e = _error;
    if (e != null && _me == null) {
      if (e is JobsApiException && e.offline) {
        return ZOfflineState(
          key: const Key('dashboard-offline'),
          title: s['offlineTitle'],
          message: s['offlineBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        );
      }
      if (e is JobsApiException && e.deactivated) {
        return ZStateView(
          key: const Key('account-deactivated'),
          icon: Icons.lock_outline,
          title: s['deactivatedTitle'],
          message: s['deactivatedBody'],
        );
      }
      if (e is JobsApiException && e.notLinked) {
        return ZStateView(
          key: const Key('account-waiting'),
          icon: Icons.hourglass_empty,
          title: s['waitingLinkTitle'],
          message: s['waitingLinkBody'],
          actionLabel: s['acceptInvite'],
          onAction: _acceptInvite,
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    const emerald = Color(0xFF047857);
    final initials = me.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['tabHome'], style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: dark ? const Color(0xFF173325) : const Color(0xFFE7F6EC),
                child: Text(
                  initials.isEmpty ? 'Z' : initials,
                  style: const TextStyle(color: emerald, fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s['greeting']}, ${me.name}!',
                      key: const Key('dashboard-greeting'),
                      style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      me.specialtyFor(s.lang) ?? me.partnerName,
                      style: t.bodyMedium?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          AvailabilityCard(
            api: widget.api,
            initialAvailable: me.available,
            onChanged: (updated) {
              if (mounted) setState(() => _me = updated);
            },
          ),
          if (fresh.isNotEmpty) ...[
            const SizedBox(height: ZSpace.md),
            ZCard(
              key: const Key('new-job-banner'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.notifications_active_outlined,
                        color: z.primary,
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Text(s['newJobBanner'], style: t.titleMedium),
                      ),
                    ],
                  ),
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    s['newJobBannerBody'],
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                  const SizedBox(height: ZSpace.sm),
                  Text(
                    '${fresh.first.serviceTitle} · ${formatWhen(s.lang, fresh.first.slot)}',
                    style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: ZSpace.sm),
                  FilledButton(
                    key: const Key('new-job-open'),
                    onPressed: () => _open(fresh.first),
                    child: Text(s['openJob']),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: ZSpace.lg),
          _summaryHeader(context, s, t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _SummaryTile(
                  key: const Key('summary-assigned'),
                  icon: Icons.calendar_month_outlined,
                  value: assignedToday,
                  label: s['assignedCount'],
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: _SummaryTile(
                  key: const Key('summary-inwork'),
                  icon: Icons.play_circle,
                  value: inWorkToday,
                  label: s['inWorkCount'],
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: _SummaryTile(
                  key: const Key('summary-done'),
                  icon: Icons.check_circle,
                  value: doneToday,
                  label: s['doneTodayCount'],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.lg),
          Text(s['nextJob'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: ZSpace.sm),
          if (next.isEmpty)
            ZCard(
              child: Text(
                s['noJobsToday'],
                style: t.bodyMedium?.copyWith(color: z.muted),
              ),
            )
          else
            Material(
              key: const Key('next-job-card'),
              color: z.card,
              elevation: 1,
              shadowColor: Colors.black.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _open(next.first),
                child: Padding(
                  padding: const EdgeInsets.all(ZSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: dark ? const Color(0xFF173325) : const Color(0xFFE7F6EC),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.handyman_outlined, color: emerald, size: 24),
                          ),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: ZSpace.sm,
                                  runSpacing: ZSpace.xs,
                                  alignment: WrapAlignment.spaceBetween,
                                  children: [
                                    Text(next.first.serviceTitle, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                                    ZStatusBadge(
                                      kind: kindOf(next.first.status),
                                      label: statusLabel(s, next.first.status),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: ZSpace.xs),
                                Row(
                                  children: [
                                    Icon(Icons.location_on_outlined, size: 16, color: z.muted),
                                    const SizedBox(width: ZSpace.xs),
                                    Flexible(
                                      child: Text(
                                        next.first.address,
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.bodyMedium?.copyWith(color: z.muted),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Icon(Icons.schedule_outlined, size: 16, color: z.muted),
                                    const SizedBox(width: ZSpace.xs),
                                    Flexible(
                                      child: Text(
                                        formatWhen(s.lang, next.first.slot),
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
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
                      const SizedBox(height: ZSpace.md),
                      SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          key: const Key('next-job-open'),
                          onPressed: () => _open(next.first),
                          icon: const Icon(Icons.navigation, size: 18),
                          label: Text(s['openJob'], style: const TextStyle(fontWeight: FontWeight.w700)),
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ],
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
  });
  final IconData icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    const emerald = Color(0xFF047857);
    return Container(
      padding: const EdgeInsets.all(ZSpace.sm),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF173325) : const Color(0xFFE7F6EC),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: dark ? Colors.white.withValues(alpha: 0.12) : Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: emerald, size: 20),
              ),
              const SizedBox(width: ZSpace.sm),
              Text('$value', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.bodyMedium?.copyWith(color: z.muted),
          ),
        ],
      ),
    );
  }
}
