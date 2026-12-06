import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'strings.dart';

ZStatusKind kindOf(JobStatus s) => switch (s) {
  JobStatus.assigned => ZStatusKind.pending,
  JobStatus.accepted ||
  JobStatus.enRoute ||
  JobStatus.arrived => ZStatusKind.confirmed,
  JobStatus.inProgress => ZStatusKind.pending,
  JobStatus.completed => ZStatusKind.success,
};

String statusLabel(Strings s, JobStatus st) => switch (st) {
  JobStatus.assigned => s['sNew'],
  JobStatus.accepted => s['sAccepted'],
  JobStatus.enRoute => s['sEnRoute'],
  JobStatus.arrived => s['sArrived'],
  JobStatus.inProgress => s['sInProgress'],
  JobStatus.completed => s['sCompleted'],
};

/// The specialist's jobs, read from the server. Sorted by time, not filtered: finished jobs stay visible below the active ones.
class JobsScreen extends StatefulWidget {
  const JobsScreen({
    super.key,
    required this.api,
    this.onSignOut,
    this.history,
  });
  final JobsApi api;

  /// Shown as an app-bar action only when set (the shell keeps sign-out in the profile).
  final VoidCallback? onSignOut;

  /// `null`: every job; `false`: active jobs only; `true`: completed jobs only.
  final bool? history;

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  List<Job>? _jobs;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final jobs = await widget.api.list();
      if (!mounted) return;
      setState(() {
        _jobs = jobs;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _open(Job job) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobScreen(job: job, api: widget.api),
      ),
    );
    if (mounted) _load(); // the job may have changed on the way: the list always reflects the server
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: Icon(
          Icons.work_outline,
          color: Theme.of(context).colorScheme.primary,
        ),
        titleSpacing: 0,
        title: Text(
          s['appName'],
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('refresh'),
            tooltip: s['refresh'],
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          if (widget.onSignOut != null)
            IconButton(
              key: const Key('sign-out'),
              tooltip: s['signOut'],
              onPressed: widget.onSignOut,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.md,
              ZSpace.md,
              0,
            ),
            child: Text(
              widget.history == true ? s['tabHistory'] : s['jobs'],
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _jobs == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    final e = _error;
    if (e != null && _jobs == null) {
      if (e is JobsApiException && e.notLinked) {
        return ZStateView(
          key: const Key('not-linked'),
          icon: Icons.link_off,
          title: s['notLinkedTitle'],
          message: s['notLinkedBody'],
        );
      }
      return ZErrorState(
        key: const Key('jobs-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final jobs =
        _jobs!
            .where(
              (j) =>
                  widget.history == null ||
                  (j.status == JobStatus.completed) == widget.history,
            )
            .toList()
          ..sort((a, b) {
            final ac = a.status == JobStatus.completed ? 1 : 0,
                bc = b.status == JobStatus.completed ? 1 : 0;
            return ac != bc ? ac - bc : a.slot.compareTo(b.slot);
          });
    if (jobs.isEmpty) {
      return ZEmptyState(
        key: const Key('jobs-empty'),
        title: widget.history == null
            ? s['jobsEmptyTitle']
            : widget.history!
            ? s['historyEmptyTitle']
            : s['activeEmptyTitle'],
        message: widget.history == null
            ? s['jobsEmptyBody']
            : widget.history!
            ? s['historyEmptyBody']
            : s['activeEmptyBody'],
        actionLabel: s['refresh'],
        onAction: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: jobs.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
        itemBuilder: (context, i) {
          final j = jobs[i];
          return ZCard(
            key: Key('job-${j.id}'),
            onTap: () => _open(j),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: ZSpace.sm,
                  runSpacing: ZSpace.xs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      j.serviceTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    ZStatusBadge(
                      kind: kindOf(j.status),
                      label: statusLabel(s, j.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                _JobListFact(
                  icon: Icons.schedule,
                  value: formatWhen(s.lang, j.slot),
                ),
                const SizedBox(height: ZSpace.xs),
                _JobListFact(
                  icon: Icons.location_on_outlined,
                  value: j.address,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _JobListFact extends StatelessWidget {
  const _JobListFact({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = ZangarColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Text(value, style: TextStyle(color: colors.muted)),
        ),
      ],
    );
  }
}
