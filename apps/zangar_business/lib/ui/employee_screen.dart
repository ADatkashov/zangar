import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import 'biz_colors.dart';
import 'employee_action_list.dart';
import 'employee_activity_screen.dart';
import 'employee_reviews_screen.dart';
import 'pro_link_screen.dart';
import 'specialist_schedule_screen.dart';
import 'biz_chrome.dart';
import 'strings.dart';
import 'specialist_form.dart' show SpecialistFormScreen;
import 'employee_orders_screen.dart';
import 'employee_toggle_sheet.dart';
import 'employee_schedule_card.dart';
import 'employee_stats_card.dart';
import 'employee_profile_card.dart';
import 'employee_pro_card.dart';
import 'employee_tabs.dart';
import '../realtime/live_reload.dart';

export 'employee_orders_screen.dart' show EmployeeOrdersScreen;

/// One specialist: the real server state, partner-editable profile fields (phone,
/// specialization, experience), server-computed statistics, the ZANGAR Pro link, the
/// specialist's orders and the employment actions. A personal schedule from the
/// reference still has no partner contract (B10).
class EmployeeScreen extends StatefulWidget {
  const EmployeeScreen({super.key, required this.api, this.services, required this.specialist});
  final ServicesApi? services;

  final OrdersApi api;
  final Specialist specialist;

  @override
  State<EmployeeScreen> createState() => _EmployeeScreenState();
}

class _EmployeeScreenState extends State<EmployeeScreen> with LiveReload<EmployeeScreen> {
  late Specialist _specialist = widget.specialist;
  bool _busy = false;
  String? _error;
  SpecialistStats? _stats;
  bool _statsFailed = false;
  List<WorkDay>? _schedule;
  EmployeeTab _tab = EmployeeTab.info;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.availability, RealtimeTopics.membership, RealtimeTopics.order, RealtimeTopics.review};

  @override
  bool get liveBusy => _busy;

  @override
  Future<void> liveReload() async {
    await _reload();
    if (mounted) await _loadStats();
  }

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final stats = await widget.api.specialistStats(widget.specialist.id);
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _statsFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _statsFailed = _stats == null);
    }
    // Effective schedule subtitle (ref 49 «График работы» row): personal hours
    // when set, else the partner schedule; best-effort, absence hides the subtitle.
    try {
      final own = await widget.api.specialistSchedule(widget.specialist.id);
      final effective = own.isNotEmpty ? own : await widget.api.schedule();
      if (mounted) setState(() => _schedule = effective.isEmpty ? null : effective);
    } catch (_) {
      // subtitle stays hidden
    }
  }

  Future<void> _edit() async {
    if (_busy) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => SpecialistFormScreen(api: widget.api, services: widget.services, existing: _specialist),
      ),
    );
    if (saved == true && mounted) await _reload();
  }

  /// The edit sheet does not return the saved row, so the profile reads it back from the server.
  Future<void> _reload() async {
    try {
      final all = await widget.api.specialists();
      if (!mounted) return;
      setState(() {
        _specialist = all.firstWhere((person) => person.id == _specialist.id, orElse: () => _specialist);
      });
    } catch (_) {
      // the profile keeps the last known row; the list reloads on the next visit
    }
  }

  /// B13: re-sends an outstanding invitation (fresh 7-day window), then shows the server row again.
  Future<void> _resendInvite() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await widget.api.resendInvite(_specialist.id);
      if (!mounted) return;
      setState(() {
        _specialist = updated;
        _busy = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = Strings.of(context)['actionFailed'];
        });
      }
    }
  }

  Future<void> _toggle() async {
    if (_busy) return;
    final s = Strings.of(context);
    final deactivate = _specialist.active;
    // Refs 56/67: bottom sheets with the consequences spelled out.
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => EmployeeToggleSheet(specialist: _specialist, deactivate: deactivate),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await widget.api.updateSpecialist(
        _specialist.id,
        name: _specialist.name,
        active: !deactivate,
        available: _specialist.available,
      );
      if (!mounted) return;
      setState(() {
        _specialist = updated;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['employeeSaved'])));
    } on OrdersApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.hasLiveJobs ? s['hasLiveJobs'] : s['actionFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = s['actionFailed'];
      });
    }
  }

  /// Ref 66: the full Pro-linking screen; on return the specialist record
  /// is re-read so a linking done elsewhere shows immediately.
  Future<void> _openProLink() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProLinkScreen(api: widget.api, specialist: _specialist),
      ),
    );
    try {
      final all = await widget.api.specialists();
      if (!mounted) return;
      for (final person in all) {
        if (person.id == _specialist.id) setState(() => _specialist = person);
      }
    } catch (_) {
      // keep the last known record
    }
  }

  Future<void> _openOrders() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmployeeOrdersScreen(api: widget.api, specialist: _specialist),
      ),
    );
  }

  Future<void> _openReviews() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmployeeReviewsScreen(api: widget.api, specialist: _specialist),
      ),
    );
  }

  Future<void> _openActivity() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmployeeActivityScreen(api: widget.api, specialist: _specialist),
      ),
    );
  }

  Future<void> _openSchedule() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SpecialistScheduleScreen(api: widget.api, specialist: _specialist),
      ),
    );
  }

  Widget _navRows(Strings s) {
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    Widget row(IconData icon, String title, String? sub, VoidCallback? onTap, Key key, {Key? subKey}) => InkWell(
      key: key,
      borderRadius: BorderRadius.circular(20),
      onTap: _busy ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: BizColors.brandTrack, borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: BizColors.brand),
            ),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  if (sub != null && sub.isNotEmpty)
                    Text(sub, key: subKey, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: BizColors.brand),
          ],
        ),
      ),
    );
    // Ref 49: each navigation row is its own card.
    Widget card(Widget child) => DecoratedBox(
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: BizColors.shadow, blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: child,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.md),
      child: Column(
        children: [
          card(
            row(
              Icons.work_outline,
              s['teamMainInfo'],
              _specialist.experienceYears == null ? null : '${s['specialistExperience']}: ${_specialist.experienceYears}',
              _canWrite ? _edit : null,
              const Key('employee-row-info'),
              subKey: const Key('employee-experience'),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          // No subtitle: the identity card already shows the specialty (ref 49),
          // and the contract has no separate specialization description to repeat it.
          card(row(Icons.handyman_outlined, s['teamSpecializations'], null, _canWrite ? _edit : null, const Key('employee-row-spec'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return Scaffold(
      body: Column(
        children: [
          _header(s),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                EmployeeProfileCard(specialist: _specialist, stats: _stats, showContacts: _tab == EmployeeTab.info),
                const SizedBox(height: ZSpace.md),
                EmployeeTabBar(selected: _tab, onSelected: (tab) => setState(() => _tab = tab)),
                const SizedBox(height: ZSpace.md),
                ...switch (_tab) {
                  EmployeeTab.info => _infoTab(s),
                  EmployeeTab.schedule => _scheduleTab(s),
                  EmployeeTab.orders => [EmployeeOrdersScreen(api: widget.api, specialist: _specialist, embedded: true)],
                  EmployeeTab.actions => _actionsTab(s),
                },
                if (_error != null) ...[
                  const SizedBox(height: ZSpace.md),
                  Text(
                    _error!,
                    key: const Key('employee-error'),
                    style: theme.textTheme.bodyMedium?.copyWith(color: colors.danger, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _infoTab(Strings s) => [
    _navRows(s),
    // The counters open the full order list of this employee (ref 54).
    GestureDetector(
      key: const Key('employee-stats-open'),
      behavior: HitTestBehavior.opaque,
      onTap: _busy ? null : _openOrders,
      child: EmployeeStatsCard(stats: _stats, failed: _statsFailed, onRetry: _loadStats),
    ),
    const SizedBox(height: ZSpace.md),
    EmployeeProCard(specialist: _specialist, onTap: _busy || !_canWrite ? null : _openProLink),
    if (_specialist.inviteStatus != null && _canWrite) ..._invite(s),
  ];

  bool get _canWrite => PartnerAccessScope.of(context).canWriteSchedule;

  List<Widget> _invite(Strings s) => [
    const SizedBox(height: ZSpace.sm),
    Text(
      _specialist.inviteStatus == 'pending' ? s['invitePending'] : s['inviteExpired'],
      key: const Key('employee-invite-status'),
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: ZSpace.sm),
    OutlinedButton.icon(
      key: const Key('employee-invite-resend'),
      onPressed: _busy ? null : _resendInvite,
      icon: const Icon(Icons.mail_outline),
      label: Text(s['resendInvite']),
    ),
  ];

  List<Widget> _scheduleTab(Strings s) => [
    EmployeeScheduleCard(days: _schedule, onOpen: _busy ? null : _openSchedule),
    EmployeeActionList(
      enabled: !_busy,
      actions: [
        (key: const Key('employee-activity'), icon: Icons.calendar_month_outlined, label: s['employeeActivityTitle'], onTap: _openActivity),
      ],
    ),
  ];

  /// Ref 56: edit, schedule, reviews, then the separate red employment action.
  List<Widget> _actionsTab(Strings s) {
    final danger = ZangarColors.of(context).danger;
    return [
      EmployeeActionList(
        enabled: !_busy,
        actions: [
          if (_canWrite) (key: const Key('employee-edit'), icon: Icons.edit_outlined, label: s['employeeEditProfile'], onTap: _edit),
          (key: const Key('employee-schedule'), icon: Icons.calendar_today_outlined, label: s['employeeSetSchedule'], onTap: _openSchedule),
          (key: const Key('employee-reviews'), icon: Icons.star_outline, label: s['employeeReviewsTitle'], onTap: _openReviews),
        ],
      ),
      const SizedBox(height: ZSpace.md),
      if (_canWrite) OutlinedButton.icon(
        key: const Key('employee-toggle'),
        style: OutlinedButton.styleFrom(
          foregroundColor: _specialist.active ? danger : null,
          side: _specialist.active ? BorderSide(color: danger) : null,
          minimumSize: const Size.fromHeight(56),
        ),
        onPressed: _busy ? null : _toggle,
        icon: Icon(_specialist.active ? Icons.block : Icons.play_circle_outline),
        label: Text(_specialist.active ? s['employeeDeactivate'] : s['employeeActivate']),
      ),
    ];
  }

  /// Violet reference header (ref 49): shared brand lockup, back + centered title, overflow edit menu.
  Widget _header(Strings s) => BizHeader(
    title: s['employeeProfile'],
    onBack: () => Navigator.of(context).maybePop(),
    trailing: [
      if (_canWrite) PopupMenuButton<String>(
        key: const Key('employee-menu'),
        tooltip: s['employeeEditProfile'],
        icon: const Icon(Icons.more_horiz),
        enabled: !_busy,
        onSelected: (_) => _edit(),
        itemBuilder: (context) => [PopupMenuItem(value: 'edit', child: Text(s['employeeEditProfile']))],
      ),
    ],
  );
}
