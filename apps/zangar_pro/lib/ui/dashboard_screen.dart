import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_card.dart';
import 'job_screen.dart';
import 'restricted_state.dart';
import 'jobs_screen.dart' show kindOf, statusLabel;
import 'pro_chrome.dart';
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
    final initials = me.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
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
                // No licensed/real photo exists for a master (no photo API): initials avatar, same 97dp circle.
                Container(
                  width: MediaQuery.sizeOf(context).width < 360 ? 64 : 97,
                  height: MediaQuery.sizeOf(context).width < 360 ? 64 : 97,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initials.isEmpty ? 'Z' : initials,
                    textScaler: TextScaler.noScaling,
                    style: heading.copyWith(color: z.primary, fontSize: 32),
                  ),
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
          ),
          // Ref 14 banner only for a new order that is not already the highlighted next job below.
          if (fresh.isNotEmpty &&
              (next.isEmpty || fresh.first.id != next.first.id)) ...[
            const SizedBox(height: ZSpace.md),
            _NewJobBanner(
              key: const Key('new-job-banner'),
              title: s['newJobBanner'],
              body: s['newJobBannerBody'],
              job:
                  '${fresh.first.serviceTitle} · ${formatWhen(s.lang, fresh.first.slot)}',
              openLabel: s['openJob'],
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
  const _NewJobBanner({
    super.key,
    required this.title,
    required this.body,
    required this.job,
    required this.openLabel,
    required this.onOpen,
  });
  final String title;
  final String body;
  final String job;
  final String openLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A8A5C), Color(0xFF087552)],
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.notifications_none_rounded,
                color: Colors.white,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            job,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 46,
            child: FilledButton(
              key: const Key('new-job-open'),
              onPressed: onOpen,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: z.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                openLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ),
          ),
        ],
      ),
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
                        formatWhen(s.lang, job.slot),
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
