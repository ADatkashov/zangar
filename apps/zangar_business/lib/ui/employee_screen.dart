import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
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
import 'employee_card.dart';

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

class _EmployeeScreenState extends State<EmployeeScreen> {
  late Specialist _specialist = widget.specialist;
  bool _busy = false;
  String? _error;
  SpecialistStats? _stats;
  bool _statsFailed = false;
  List<WorkDay>? _schedule;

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
      if (mounted) setState(() => _statsFailed = true);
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
    Widget row(IconData icon, String title, String? sub, VoidCallback onTap, Key key, {Key? subKey}) => InkWell(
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
              decoration: BoxDecoration(color: const Color(0xFFF1EEFB), borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: const Color(0xFF7025EF)),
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
            const Icon(Icons.chevron_right, color: Color(0xFF7025EF)),
          ],
        ),
      ),
    );
    // Ref 49: each navigation row is its own card.
    Widget card(Widget child) => DecoratedBox(
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x142A0C8C), blurRadius: 16, offset: Offset(0, 4))],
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
              _edit,
              const Key('employee-row-info'),
              subKey: const Key('employee-experience'),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          // No subtitle: the identity card already shows the specialty (ref 49),
          // and the contract has no separate specialization description to repeat it.
          card(row(Icons.handyman_outlined, s['teamSpecializations'], null, _edit, const Key('employee-row-spec'))),
        ],
      ),
    );
  }

  /// «График работы» row (ref 49, after the statistics card): opens the personal
  /// schedule editor; the subtitle is the effective uniform range when known.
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
                EmployeeProfileCard(specialist: _specialist, stats: _stats),
                const SizedBox(height: ZSpace.md),
                _navRows(s),
                EmployeeStatsCard(stats: _stats, failed: _statsFailed, onRetry: _loadStats),
                const SizedBox(height: ZSpace.md),
                EmployeeScheduleCard(days: _schedule, onOpen: _busy ? null : _openSchedule),
                const SizedBox(height: ZSpace.md),
                GestureDetector(
                  key: const Key('employee-pro-card'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _busy ? null : _openProLink,
                  child: EmployeeCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF2E2350)
                                    : const Color(0xFFF1EBFF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.smartphone_outlined, color: const Color(0xFF7025EF), size: 22),
                            ),
                            const SizedBox(width: ZSpace.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s['linkStatusTitle'],
                                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    _specialist.linked ? s['linkHowBody'].split('\n').first : s['linkHint'],
                                    style: theme.textTheme.bodySmall?.copyWith(color: colors.muted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: ZSpace.sm),
                            Container(
                              key: const Key('employee-link-pill'),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _specialist.linked ? const Color(0xFFD9FBE7) : colors.skeleton,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _specialist.linked ? Icons.check_circle : Icons.info_outline,
                                    size: 13,
                                    color: _specialist.linked ? const Color(0xFF067647) : colors.muted,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      _specialist.linked ? s['linked'] : s['notLinked'],
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: _specialist.linked ? const Color(0xFF067647) : colors.muted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: ZSpace.md),
                FilledButton.icon(
                  key: const Key('employee-edit'),
                  onPressed: _busy ? null : _edit,
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(s['employeeEditProfile']),
                ),
                const SizedBox(height: ZSpace.sm),
                OutlinedButton.icon(
                  key: const Key('employee-toggle'),
                  style: _specialist.active ? OutlinedButton.styleFrom(foregroundColor: colors.danger) : null,
                  onPressed: _busy ? null : _toggle,
                  icon: Icon(_specialist.active ? Icons.pause_circle_outline : Icons.play_circle_outline),
                  label: Text(_specialist.active ? s['employeeDeactivate'] : s['employeeActivate']),
                ),
                const SizedBox(height: ZSpace.sm),
                OutlinedButton.icon(
                  key: const Key('employee-orders'),
                  onPressed: _busy ? null : _openOrders,
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: Text(s['employeeOrders']),
                ),
                const SizedBox(height: ZSpace.sm),
                OutlinedButton.icon(
                  key: const Key('employee-reviews'),
                  onPressed: _busy ? null : _openReviews,
                  icon: const Icon(Icons.star_outline),
                  label: Text(s['employeeReviewsTitle']),
                ),
                const SizedBox(height: ZSpace.sm),
                OutlinedButton.icon(
                  key: const Key('employee-activity'),
                  onPressed: _busy ? null : _openActivity,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(s['employeeActivityTitle']),
                ),
                const SizedBox(height: ZSpace.sm),
                OutlinedButton.icon(
                  key: const Key('employee-schedule'),
                  onPressed: _busy ? null : _openSchedule,
                  icon: const Icon(Icons.schedule_outlined),
                  label: Text(s['specialistScheduleTitle']),
                ),
                if (_specialist.inviteStatus != null) ...[
                  const SizedBox(height: ZSpace.sm),
                  Text(
                    _specialist.inviteStatus == 'pending' ? s['invitePending'] : s['inviteExpired'],
                    key: const Key('employee-invite-status'),
                    style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: ZSpace.sm),
                  OutlinedButton.icon(
                    key: const Key('employee-invite-resend'),
                    onPressed: _busy ? null : _resendInvite,
                    icon: const Icon(Icons.mail_outline),
                    label: Text(s['resendInvite']),
                  ),
                ],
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

  /// Violet reference header (ref 49): shared brand lockup, back + centered title, overflow edit menu.
  Widget _header(Strings s) => BizHeader(
    title: s['employeeProfile'],
    onBack: () => Navigator.of(context).maybePop(),
    trailing: [
      PopupMenuButton<String>(
        key: const Key('employee-menu'),
        tooltip: s['employeeEditProfile'],
        icon: const Icon(Icons.more_horiz, color: Colors.white),
        enabled: !_busy,
        onSelected: (_) => _edit(),
        itemBuilder: (context) => [PopupMenuItem(value: 'edit', child: Text(s['employeeEditProfile']))],
      ),
    ],
  );
}
