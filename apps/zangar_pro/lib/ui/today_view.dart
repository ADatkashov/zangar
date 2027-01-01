import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty/domain_switch.dart';
import '../jobs/models.dart';
import 'dashboard_summary.dart';
import 'job_maps.dart';
import 'job_status.dart';
import 'location_sharing_card.dart';
import 'pro_kit.dart';
import 'pro_v31.dart';
import 'slide_action.dart';
import 'strings.dart';
import 'today_job_card.dart';
import 'today_widgets.dart';

/// Photo counts of the job on screen; null means unknown.
class TodayPhotos {
  /// The job these counts were read for.
  final String? jobId;
  const TodayPhotos({this.jobId, this.client, this.before, this.after});
  final int? client;
  final int? before;
  final int? after;
}

/// What the Today screen can do; the host owns the requests.
class TodayActions {
  const TodayActions({
    required this.refresh,
    required this.open,
    required this.step,
    required this.decline,
    required this.call,
    required this.chat,
    required this.route,
    required this.becomeAvailable,
    required this.openOrders,
    this.stages,
  });
  final Future<void> Function() refresh;
  final void Function(Job job) open;
  final void Function(Job job, JobAction action) step;
  final void Function(Job job) decline;
  final void Function(Job job) call;

  /// Null where the app has no chat.
  final void Function(Job job)? chat;
  final void Function(Job job) route;
  final VoidCallback becomeAvailable;
  final VoidCallback? openOrders;

  /// The «Этапы и комментарий» row of a job in work.
  final Widget Function(Job job, Object reread)? stages;
}

/// V3.1 «Сегодня»: the availability row, the current job or the new assignment, what follows, the day's figures,
/// and the one action of the moment in the bottom zone.
class TodayView extends StatelessWidget {
  const TodayView({
    super.key,
    required this.me,
    required this.day,
    required this.focus,
    required this.photos,
    required this.income,
    required this.busy,
    required this.availability,
    required this.actions,
  });

  final ProMe me;
  final DashboardDay day;
  final TodayFocus focus;
  final TodayPhotos photos;

  /// Confirmed payments of today; null when they could not be read, shown as a dash.
  final int? income;
  final bool busy;
  final Widget availability;
  final TodayActions actions;

  /// Off the line only a job already under way stays on screen with its action.
  Job? get _current {
    final current = focus.current;
    if (me.available || (current?.status.index ?? 0) >= JobStatus.enRoute.index) return current;
    return null;
  }

  Job? get _fresh => me.available ? focus.fresh : null;

  @override
  Widget build(BuildContext context) => ProV31(
    child: Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(builder: _layout),
    ),
  );

  /// The domain chip (two domains only) left of the availability control; above it when the width or the text size
  /// leaves no room for both.
  Widget _statusRow(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < 360 || MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(alignment: AlignmentDirectional.centerStart, child: ProDomainChip()),
          availability,
        ],
      );
    }
    return Row(
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width * .45),
          child: const ProDomainChip(),
        ),
        Expanded(child: availability),
      ],
    );
  }

  Widget _layout(BuildContext context, BoxConstraints box) {
    final bottom = _foot(context);
    // A short screen or large text keeps the action inside the scroll, so it never covers the content.
    final pinned = box.maxHeight >= 560 && MediaQuery.textScalerOf(context).scale(10) <= 13;
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: actions.refresh,
            child: ListView(
              key: me.available ? const Key('today-list') : const Key('dashboard-unavailable'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 4, 20, ZSpace.md),
              children: [..._content(context), if (!pinned) bottom],
            ),
          ),
        ),
        if (pinned) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 8), child: bottom),
      ],
    );
  }

  List<Widget> _content(BuildContext context) {
    final s = Strings.of(context);
    final job = _current;
    final fresh = _fresh;
    // Off the line nothing may vanish: an unanswered assignment stays in the list.
    final later = [if (!me.available && job == null) ?focus.current, if (!me.available) ?focus.fresh, ...focus.later];
    return [
      _statusRow(context),
      const SizedBox(height: ZSpace.sm),
      if (!me.available) ..._offLine(s),
      if (fresh != null)
        TodayNewAssignment(
          key: const Key('new-job-banner'),
          job: fresh,
          when: _when(s, fresh.slot),
          onOpen: () => actions.open(fresh),
        ),
      if (job != null) ..._jobBlock(context, job),
      if (job == null && fresh == null && later.isEmpty && me.available) const _Empty(),
      if (later.isNotEmpty) ..._next(context, later, underJob: job != null),
      if (job != null) ...[const SizedBox(height: ZSpace.sm), _figures(s)],
    ];
  }

  Widget _figures(Strings s) => InkWell(
    key: const Key('summary-view-all'),
    onTap: actions.openOrders,
    child: TodayFigures(
      figures: [
        ('summary-income', income == null ? '—' : ProKit.money(income!), s['paymentsToday']),
        ('summary-inwork', '${day.inWorkToday}', s['inWorkCount']),
        ('summary-assigned', '${day.assignedToday}', s['assignedCount']),
        ('summary-done', '${day.doneToday}', s['doneTodayCount']),
      ],
    ),
  );

  /// Without a job card the figures rest above the action, at the foot of the screen.
  Widget _foot(BuildContext context) {
    final action = _bottom(context);
    if (_current != null) return action!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _figures(Strings.of(context)),
        if (action != null) ...[const SizedBox(height: ZSpace.sm), action],
      ],
    );
  }

  List<Widget> _offLine(Strings s) => [
    _OffLineNotice(title: s['todayOffTitle'], body: s['todayOffBody']),
    const SizedBox(height: ZSpace.sm),
    FilledButton(
      key: const Key('become-available'),
      onPressed: actions.becomeAvailable,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      child: Text(s['becomeAvailable']),
    ),
    const SizedBox(height: ZSpace.md),
  ];

  /// The following orders: under a job only the next one, otherwise a «Дальше» list.
  List<Widget> _next(BuildContext context, List<Job> later, {required bool underJob}) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final shown = underJob ? later.take(1) : later;
    return [
      if (!underJob) ...[
        const SizedBox(height: ZSpace.md),
        Semantics(
          header: true,
          child: Text(
            s['todayNext'],
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: z.ink),
          ),
        ),
      ],
      for (final (i, next) in shown.indexed)
        TodayRow(
          key: i == 0 ? const Key('next-job-card') : Key('current-job-${next.id}'),
          icon: Icons.schedule,
          title: _sameDay(next.slot, CityTime.now())
              ? rowTitle(next)
              : '${formatDayLong(s.lang, next.slot)}, ${rowTitle(next)}',
          // Under the job card the row is the address alone; in the «Дальше» list it names the status too.
          subtitle: underJob && me.available ? next.address : '${statusLabel(s, next.status)} · ${next.address}',
          onTap: () => actions.open(next),
        ),
    ];
  }

  List<Widget> _jobBlock(BuildContext context, Job job) {
    final chat = actions.chat;
    return [
      TodayJobCard(
        key: const Key('today-job-card'),
        job: job,
        onOpen: () => actions.open(job),
        onCall: () => actions.call(job),
        onChat: chat == null ? null : () => chat(job),
      ),
      const SizedBox(height: 4),
      if (job.status != JobStatus.inProgress) _quickActions(context, job),
      const SizedBox(height: 4),
      TodayStageBar(status: job.status),
      LocationSharingCard(job: job),
      ..._workRows(context, job),
    ];
  }

  Widget _quickActions(BuildContext context, Job job) {
    final s = Strings.of(context);
    final client = photos.jobId == job.id ? photos.client : null;
    return Row(
      children: [
        if (hasDestination(job)) ...[
          Expanded(
            child: TodayQuickAction(
              key: const Key('today-route'),
              icon: Icons.location_on_outlined,
              label: s['todayRoute'],
              onTap: () => actions.route(job),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: TodayQuickAction(
            key: const Key('today-photos'),
            icon: Icons.image_outlined,
            label: client == null || client == 0 ? s['todayPhotos'] : '${s['todayPhotos']} · $client',
            onTap: () => actions.open(job),
          ),
        ),
      ],
    );
  }

  /// Price (in work) and the specialist's photos (on site); both live on the job screen.
  List<Widget> _workRows(BuildContext context, Job job) {
    final s = Strings.of(context);
    final before = photos.jobId == job.id ? photos.before : null;
    return [
      if (job.status == JobStatus.inProgress)
        TodayRow(
          key: const Key('today-price'),
          icon: Icons.receipt_long_outlined,
          title: s['priceTitle'],
          subtitle: s['todayPriceHint'],
          onTap: () => actions.open(job),
        ),
      if (job.status.index >= JobStatus.arrived.index)
        TodayRow(
          key: const Key('today-work-photos'),
          icon: Icons.photo_camera_outlined,
          title: s['todayPhotosRow'],
          subtitle: before == null
              ? ''
              : s['todayPhotosCounts'].replaceFirst('{b}', '$before').replaceFirst('{a}', '${photos.after}'),
          onTap: () => actions.open(job),
        ),
      if (job.status == JobStatus.inProgress) ?actions.stages?.call(job, photos),
    ];
  }

  /// The action of the moment: the job's next step, or the answer to a new assignment.
  Widget? _bottom(BuildContext context) {
    final s = Strings.of(context);
    final current = _current;
    if (current != null) {
      final action = current.nextActions.first;
      return SlideAction(
        key: ValueKey('today-slide-${current.id}-${action.name}'),
        label: s[action.name],
        tapLabel: s['todaySlideAlternative'],
        cancelLabel: s['slideConfirmCancel'],
        onConfirmed: busy ? null : () => actions.step(current, action),
      );
    }
    final fresh = _fresh;
    if (fresh == null) return null;
    return Row(
      children: [
        // 136:206 in frame 127:202559, so «Отклонить» stays on one line.
        Expanded(
          flex: 2,
          child: OutlinedButton(
            key: const Key('today-decline'),
            onPressed: busy ? null : () => actions.decline(fresh),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Text(s['todayDecline'], textAlign: TextAlign.center),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: FilledButton(
            key: const Key('today-accept'),
            onPressed: busy ? null : () => actions.step(fresh, JobAction.accept),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            child: Text(s['todayAccept'], textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static String _when(Strings s, DateTime slot) {
    final day = _sameDay(slot, CityTime.now()) ? s['todaySection'] : formatDayLong(s.lang, slot);
    return '$day ${clockOf(slot)}';
  }
}

/// V3.1 «Today empty» (frames 127:204344, 127:206649): the clipboard and toolbox on two circles, then the words.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Padding(
      key: const Key('today-empty'),
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        children: [
          const _EmptyArt(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 40, 16, 32),
            child: Column(
              children: [
                Text(
                  s['todayEmptyTitle'],
                  textAlign: TextAlign.center,
                  style: ZV31Text.section.copyWith(color: z.ink),
                ),
                const SizedBox(height: 12),
                Text(
                  s['todayEmptyBody'],
                  textAlign: TextAlign.center,
                  style: ZV31Text.body.copyWith(color: z.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyArt extends StatelessWidget {
  const _EmptyArt();

  static Widget _circle(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  @override
  Widget build(BuildContext context) {
    final soft = ZV31.of(context).primarySoft;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 188,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _circle(188, soft.withValues(alpha: .55)),
            _circle(128, soft),
            // Figma node 127:204373, exported from the design file.
            Positioned(top: 10, child: Image.asset('assets/today_empty.png', width: 168, height: 168)),
          ],
        ),
      ),
    );
  }
}

class _OffLineNotice extends StatelessWidget {
  const _OffLineNotice({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: z.pending.bg, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: z.pending.fg),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w700, color: z.pending.fg),
                ),
                Text(body, style: TextStyle(color: z.pending.fg)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
