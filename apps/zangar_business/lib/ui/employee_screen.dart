import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'employee_activity_screen.dart';
import 'order_screen.dart';
import 'specialist_schedule_screen.dart';
import 'queue_screen.dart' show kindOf, statusLabel;
import 'strings.dart';
import 'team_screen.dart' show SpecialistForm;

/// One specialist: the real server state, partner-editable profile fields (phone,
/// specialization, experience), server-computed statistics, the ZANGAR Pro link, the
/// specialist's orders and the employment actions. A personal schedule from the
/// reference still has no partner contract (B10).
class EmployeeScreen extends StatefulWidget {
  const EmployeeScreen({super.key, required this.api, required this.specialist});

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
  }

  Future<void> _edit() async {
    if (_busy) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => SpecialistForm(api: widget.api, existing: _specialist),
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(deactivate ? s['employeeDeactivateTitle'] : s['employeeActivateTitle']),
        content: Text(deactivate ? s['employeeDeactivateBody'] : s['employeeActivateBody']),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['back'])),
          TextButton(
            key: const Key('employee-toggle-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(deactivate ? s['employeeDeactivate'] : s['employeeActivate']),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await widget.api.updateSpecialist(_specialist.id, name: _specialist.name, active: !deactivate, available: _specialist.available);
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

  Future<void> _openOrders() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => EmployeeOrdersScreen(api: widget.api, specialist: _specialist)),
    );
  }

  Future<void> _openActivity() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => EmployeeActivityScreen(api: widget.api, specialist: _specialist)),
    );
  }

  Future<void> _openSchedule() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SpecialistScheduleScreen(api: widget.api, specialist: _specialist)),
    );
  }

  Widget _statsCard(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    if (_statsFailed) {
      return ZCard(
        key: const Key('employee-stats'),
        child: Row(
          children: [
            Expanded(
              child: Text(s['employeeStatsFailed'], key: const Key('employee-stats-failed'), style: theme.textTheme.bodyMedium?.copyWith(color: colors.danger)),
            ),
            TextButton(key: const Key('employee-stats-retry'), onPressed: _loadStats, child: Text(s['retry'])),
          ],
        ),
      );
    }
    final stats = _stats;
    if (stats == null) return const ZSkeleton(key: Key('employee-stats-loading'), height: 96);
    Widget metric(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
          child: Row(
            children: [
              Expanded(child: Text(label)),
              const SizedBox(width: ZSpace.sm),
              Text(value, style: theme.textTheme.titleMedium),
            ],
          ),
        );
    final rating = stats.ratingAvg == null
        ? '—'
        : stats.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',');
    return ZCard(
      key: const Key('employee-stats'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['employeeStatsTitle'], style: theme.textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          metric(s['completedOrders'], '${stats.completedOrders}'),
          metric(s['activeOrders'], '${stats.activeOrders}'),
          metric(s['employeePublishedReviews'], '${stats.publishedReviews}'),
          metric(s['reviewsAverage'], rating),
        ],
      ),
    );
  }

  String get _initials {
    final parts = _specialist.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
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
          _RefCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                  child: Text(_initials, style: theme.textTheme.titleLarge?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_specialist.name, key: const Key('employee-name'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      if (_specialist.specialtyFor(s.lang) != null) ...[
                        const SizedBox(height: ZSpace.xs),
                        Text(
                          _specialist.specialtyFor(s.lang)!,
                          key: const Key('employee-specialty'),
                          style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
                        ),
                      ],
                      if (_specialist.phone != null) ...[
                        const SizedBox(height: ZSpace.xs),
                        Text(_specialist.phone!, key: const Key('employee-phone'), style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                      ],
                      if (_specialist.experienceYears != null) ...[
                        const SizedBox(height: ZSpace.xs),
                        Text(
                          '${s['specialistExperience']}: ${_specialist.experienceYears}',
                          key: const Key('employee-experience'),
                          style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
                        ),
                      ],
                      const SizedBox(height: ZSpace.sm),
                      Wrap(
                        spacing: ZSpace.sm,
                        runSpacing: ZSpace.xs,
                        children: [
                          // The link state lives on the подключение card below (ref 49 pill);
                          // the identity card carries the activity/shift state only.
                          if (!_specialist.active)
                            ZStatusBadge(kind: ZStatusKind.declined, label: s['inactive'])
                          else
                            ZStatusBadge(kind: _specialist.available ? ZStatusKind.confirmed : ZStatusKind.pending, label: _specialist.available ? s['onShift'] : s['offShift']),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          _statsCard(s),
          const SizedBox(height: ZSpace.md),
          _RefCard(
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
                        color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.smartphone_outlined, color: const Color(0xFF7025EF), size: 22),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s['linkStatusTitle'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                          Text(_specialist.linked ? s['linkHowBody'].split('\n').first : s['linkHint'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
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
                const SizedBox(height: ZSpace.sm),
                Text(s['linkHowTitle'], style: theme.textTheme.titleSmall),
                const SizedBox(height: ZSpace.xs),
                Text(s['linkHowBody'], style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton.icon(key: const Key('employee-edit'), onPressed: _busy ? null : _edit, icon: const Icon(Icons.edit_outlined), label: Text(s['employeeEditProfile'])),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton.icon(key: const Key('employee-orders'), onPressed: _busy ? null : _openOrders, icon: const Icon(Icons.receipt_long_outlined), label: Text(s['employeeOrders'])),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton.icon(key: const Key('employee-activity'), onPressed: _busy ? null : _openActivity, icon: const Icon(Icons.calendar_month_outlined), label: Text(s['employeeActivityTitle'])),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton.icon(key: const Key('employee-schedule'), onPressed: _busy ? null : _openSchedule, icon: const Icon(Icons.schedule_outlined), label: Text(s['specialistScheduleTitle'])),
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
          const SizedBox(height: ZSpace.sm),
          OutlinedButton.icon(
            key: const Key('employee-toggle'),
            style: _specialist.active ? OutlinedButton.styleFrom(foregroundColor: colors.danger) : null,
            onPressed: _busy ? null : _toggle,
            icon: Icon(_specialist.active ? Icons.pause_circle_outline : Icons.play_circle_outline),
            label: Text(_specialist.active ? s['employeeDeactivate'] : s['employeeActivate']),
          ),
          if (_error != null) ...[
            const SizedBox(height: ZSpace.md),
            Text(_error!, key: const Key('employee-error'), style: theme.textTheme.bodyMedium?.copyWith(color: colors.danger, fontWeight: FontWeight.w600)),
          ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Violet reference header (ref 49): sparkle+wordmark, back + centered title, overflow edit menu.
  Widget _header(Strings s) {
    final t = Theme.of(context).textTheme;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5B21B6), Color(0xFF7025EF), Color(0xFF8B5CF6)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.sm, ZSpace.xs, ZSpace.sm, ZSpace.md),
          child: Column(
            children: [
              Row(
                children: [
                  const ZangarSparkleMark(size: 26, colors: [Colors.white, Color(0xFFE9E4FF), Color(0xFFCDBFFF)]),
                  const SizedBox(width: ZSpace.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('ZANGAR', style: t.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(6)),
                        child: const Text('BUSINESS', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1.4)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Row(
                children: [
                  BackButton(
                    color: Colors.white,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(
                      s['employeeProfile'],
                      textAlign: TextAlign.center,
                      style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                  PopupMenuButton<String>(
                    key: const Key('employee-menu'),
                    tooltip: s['employeeEditProfile'],
                    icon: const Icon(Icons.more_horiz, color: Colors.white),
                    enabled: !_busy,
                    onSelected: (_) => _edit(),
                    itemBuilder: (context) => [
                      PopupMenuItem(value: 'edit', child: Text(s['employeeEditProfile'])),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White reference card (20dp radius) over the page background; theme-aware surface.
class _RefCard extends StatelessWidget {
  const _RefCard({required this.child});

  final Widget child;
  static const _padding = EdgeInsets.all(ZSpace.md);

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: _padding, child: child),
    );
  }
}

enum _OrdersTab { all, active, completed, cancelled }

/// The orders of one specialist, read from the partner list and filtered by `specialistId`.
/// There is no price or rating in the partner contract, so those reference elements are deliberately absent.
class EmployeeOrdersScreen extends StatefulWidget {
  const EmployeeOrdersScreen({super.key, required this.api, required this.specialist});

  final OrdersApi api;
  final Specialist specialist;

  @override
  State<EmployeeOrdersScreen> createState() => _EmployeeOrdersScreenState();
}

class _EmployeeOrdersScreenState extends State<EmployeeOrdersScreen> {
  List<Order>? _orders;
  Object? _error;
  bool _loading = true;
  _OrdersTab _tab = _OrdersTab.all;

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
      final all = await widget.api.list();
      if (!mounted) return;
      setState(() {
        _orders = [for (final order in all) if (order.specialistId == widget.specialist.id) order];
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

  bool _in(_OrdersTab tab, Order order) => switch (tab) {
    _OrdersTab.all => true,
    _OrdersTab.active => order.isOpen,
    _OrdersTab.completed => order.status == OrderStatus.completed,
    // The reference has no separate "declined" tab: a declined request is shown as cancelled.
    _OrdersTab.cancelled => order.status == OrderStatus.cancelled || order.status == OrderStatus.declined,
  };

  Future<void> _open(Order order) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderScreen(order: order, api: widget.api)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s['employeeOrders']),
        actions: [IconButton(key: const Key('employee-orders-refresh'), tooltip: s['refresh'], onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _orders == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 96)),
        ],
      );
    }
    if (_error != null && _orders == null) {
      return ZErrorState(key: const Key('employee-orders-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final all = _orders ?? const <Order>[];
    final shown = [for (final order in all) if (_in(_tab, order)) order]..sort((a, b) => b.slot.compareTo(a.slot));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
          child: Row(
            children: [
              for (final tab in _OrdersTab.values)
                Padding(
                  padding: const EdgeInsets.only(right: ZSpace.sm),
                  child: ChoiceChip(
                    key: Key('employee-orders-tab-${tab.name}'),
                    label: Text('${_tabLabel(s, tab)} (${all.where((order) => _in(tab, order)).length})'),
                    selected: _tab == tab,
                    onSelected: (_) => setState(() => _tab = tab),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? ZEmptyState(key: const Key('employee-orders-empty'), title: s['employeeOrdersEmptyTitle'], message: s['employeeOrdersEmptyBody'], actionLabel: s['refresh'], onAction: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(ZSpace.md),
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
                    itemBuilder: (_, i) => _card(s, shown[i]),
                  ),
                ),
        ),
      ],
    );
  }

  String _tabLabel(Strings s, _OrdersTab tab) => switch (tab) {
    _OrdersTab.all => s['orderTabAll'],
    _OrdersTab.active => s['orderTabActive'],
    _OrdersTab.completed => s['orderTabCompleted'],
    _OrdersTab.cancelled => s['orderTabCancelled'],
  };

  Widget _card(Strings s, Order order) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return ZCard(
      key: Key('employee-order-${order.id}'),
      onTap: () => _open(order),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            children: [
              if (order.orderNumber.isNotEmpty) Text('№ ${order.orderNumber}', style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)) else const SizedBox.shrink(),
              ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          Text(order.serviceTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.schedule, size: 18, color: colors.primary),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(formatWhen(s.lang, order.slot), style: TextStyle(color: colors.muted))),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_on_outlined, size: 18, color: colors.primary),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(order.address, style: TextStyle(color: colors.muted))),
            ],
          ),
          if (order.urgent) ...[
            const SizedBox(height: ZSpace.xs),
            Text(s['urgentOrder'], style: theme.textTheme.bodySmall?.copyWith(color: colors.danger, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }
}
