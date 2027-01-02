import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import '../services/services_api.dart';
import 'deactivation_blocked_screen.dart';
import 'employee_activity_screen.dart';
import 'employee_orders_screen.dart';
import 'employee_reviews_screen.dart';
import 'employee_toggle_sheet.dart';
import 'invite_status_screen.dart';
import 'pro_link_screen.dart';
import 'specialist_form.dart' show SpecialistFormScreen;
import 'specialist_presentation.dart';
import 'specialist_schedule_screen.dart';
import 'specialist_dial.dart';
import 'strings.dart';
import 'team_v31.dart';
import 'time_off_section.dart';
import 'v31_work_theme.dart';

export 'employee_orders_screen.dart' show EmployeeOrdersScreen;

/// One specialist (BZ-V3-072): the real server state, server-computed statistics, the rows to the
/// specialist's schedule, calendar, orders, reviews and Pro link, and the employment actions.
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

  Future<void> _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  /// B13: the invitation screen may resend it, so the server row is read again afterwards.
  Future<void> _openInvite() async {
    await _push(InviteStatusScreen(api: widget.api, specialist: _specialist));
    if (mounted) await _reload();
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
      backgroundColor: Colors.transparent,
      builder: (_) => V31WorkTheme(child: EmployeeToggleSheet(specialist: _specialist, deactivate: deactivate)),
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
      if (e.hasLiveJobs) await _push(DeactivationBlockedScreen(api: widget.api, specialist: _specialist));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = s['actionFailed'];
      });
    }
  }

  /// The linking screen; the record is re-read afterwards so a link made elsewhere shows at once.
  Future<void> _openProLink() async {
    await _push(ProLinkScreen(api: widget.api, specialist: _specialist));
    if (mounted) await _reload();
  }

  Future<void> _openOrders() => _push(EmployeeOrdersScreen(api: widget.api, specialist: _specialist));

  Future<void> _openReviews() => _push(EmployeeReviewsScreen(api: widget.api, specialist: _specialist));

  Future<void> _openActivity() => _push(EmployeeActivityScreen(api: widget.api, specialist: _specialist));

  Future<void> _openSchedule() async {
    await _push(SpecialistScheduleScreen(api: widget.api, specialist: _specialist));
    if (mounted) await _loadStats();
  }

  bool get _canWrite => PartnerAccessScope.of(context).canWriteSchedule;

  @override
  Widget build(BuildContext context) => TeamPage(
    title: Strings.of(context)['employeeProfile'],
    builder: _content,
    bottom: _canWrite ? _actions : null,
  );

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final specialty = _specialist.specialtyFor(s.lang);
    final years = _specialist.experienceYears;
    final phone = _specialist.phone;
    final onShift = _specialist.active && _specialist.available;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      children: [
        TeamPersonHeader(
          name: _specialist.name,
          nameKey: const Key('employee-name'),
          lines: [
            TeamFacts([
              if (specialty != null) Text(specialty, key: const Key('employee-specialty')),
              if (years != null) Text(s['employeeExperienceFact'].replaceAll('{n}', '$years'), key: const Key('employee-experience')),
            ]),
            if (phone != null)
              Semantics(
                link: true,
                child: InkWell(onTap: () => dialSpecialist(phone), child: Text(phone, key: const Key('employee-phone'))),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TeamTag(
              !_specialist.active ? s['inactive'] : (_specialist.available ? s['employeeActive'] : s['offShift']),
              key: const Key('employee-activity-pill'),
              tone: onShift ? TeamTone.success : TeamTone.neutral,
            ),
            TeamTag(
              _specialist.linked ? s['proConnected'] : s['notLinked'],
              key: const Key('employee-link-pill'),
              tone: _specialist.linked ? TeamTone.info : TeamTone.warning,
            ),
          ],
        ),
        const SizedBox(height: 8),
        _figures(s, z),
        const SizedBox(height: 12),
        ..._rows(s),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, key: const Key('employee-error'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg)),
        ],
        if (widget.api case final SpecialistTimeOffApi timeOff when PartnerAccessScope.of(context).canReadSchedule) ...[
          const SizedBox(height: 20),
          TimeOffSection(api: timeOff, specialistId: _specialist.id, canWrite: _canWrite),
        ],
      ],
    );
  }

  /// Server statistics; the cards open the specialist's orders.
  Widget _figures(Strings s, ZV31 z) {
    if (_statsFailed) {
      return Row(
        key: const Key('employee-stats'),
        children: [
          Expanded(
            child: Text(s['employeeStatsFailed'], key: const Key('employee-stats-failed'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
          ),
          TextButton(key: const Key('employee-stats-retry'), onPressed: _loadStats, child: Text(s['retry'])),
        ],
      );
    }
    final stats = _stats;
    if (stats == null) return const ZSkeleton(key: Key('employee-stats-loading'), height: 96);
    return GestureDetector(
      key: const Key('employee-stats-open'),
      behavior: HitTestBehavior.opaque,
      onTap: _busy ? null : _openOrders,
      child: TeamMetricRow([
        TeamMetric(
          key: const Key('employee-stats'),
          label: s['employeeTabOrders'],
          value: '${stats.completedOrders}',
          valueKey: const Key('employee-stat-completed'),
          note: s['employeeCompletedNote'],
        ),
        TeamMetric(
          label: s['employeeRatingTitle'],
          value: stats.ratingAvg == null ? '—' : ratingText(s.lang, stats.ratingAvg!),
          valueKey: const Key('employee-stat-rating'),
          note: reviewCountText(s.lang, stats.publishedReviews),
        ),
      ]),
    );
  }

  List<Widget> _rows(Strings s) {
    Widget row(Key key, IconData icon, String title, VoidCallback? onTap, {String? subtitle}) => KeyedSubtree(
      key: key,
      child: ZV31ListRow(leading: TeamIconTile(icon), title: title, subtitle: subtitle, onTap: _busy ? null : onTap),
    );
    final invite = switch (_specialist.inviteStatus) {
      'pending' => s['invitePending'],
      'expired' => s['inviteExpired'],
      _ => null,
    };
    final rows = [
      row(
        const Key('employee-schedule'),
        Icons.calendar_today_outlined,
        s['workScheduleTitle'],
        _openSchedule,
        subtitle: specialistScheduleLabel(s, _schedule),
      ),
      row(const Key('employee-activity'), Icons.grid_view_outlined, s['employeeActivityTitle'], _openActivity),
      row(const Key('employee-row-orders'), Icons.receipt_long_outlined, s['employeeOrders'], _openOrders),
      row(const Key('employee-reviews'), Icons.star_outline, s['employeeReviewsShort'], _openReviews),
      row(const Key('employee-pro-card'), Icons.call_outlined, s['proLinkTitle'], _canWrite ? _openProLink : null),
      if (invite != null && _canWrite)
        row(const Key('employee-invite-row'), Icons.mail_outline, s['inviteTitle'], _openInvite, subtitle: invite),
    ];
    return [for (final (i, child) in rows.indexed) ...[if (i > 0) const Divider(height: 1), child]];
  }

  Widget _actions(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          key: const Key('employee-edit'),
          onPressed: _busy ? null : _edit,
          child: Text(s['employeeEditProfile'], textAlign: TextAlign.center),
        ),
        const SizedBox(height: 4),
        TextButton(
          key: const Key('employee-toggle'),
          onPressed: _busy ? null : _toggle,
          child: Text(_specialist.active ? s['empDeactivateBtn'] : s['employeeActivate'], textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
