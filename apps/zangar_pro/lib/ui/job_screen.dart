import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'estimate_editor_screen.dart';
import 'job_map_screen.dart';
import 'pro_chrome.dart';
import 'jobs_screen.dart' show statusLabel;
import 'photos_section.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// One job. Big one-hand buttons for the next step only; every press goes to the server and the screen shows the server's answer.
class JobScreen extends StatefulWidget {
  const JobScreen({
    super.key,
    required this.job,
    required this.api,
    this.picker,
    this.uploader,
  });
  final Job job;
  final JobsApi api;
  final PhotoPicker? picker;
  final PhotoUploader? uploader;

  @override
  State<JobScreen> createState() => _JobScreenState();
}

class _JobScreenState extends State<JobScreen> {
  late Job _job = widget.job;
  late final PhotoPicker _picker = widget.picker ?? SystemPhotoPicker();
  late final PhotoUploader _uploader = widget.uploader ?? HttpPhotoUploader();
  bool _busy = false;
  bool _justCompleted = false;
  String? _message;
  List<Estimate> _estimates = const [];
  List<JobPhoto> _photos = const [];

  bool get _priceStage =>
      _job.status == JobStatus.arrived || _job.status == JobStatus.inProgress;

  /// The customer may be called while the job is live (not completed/cancelled).
  bool get _callable => _job.status.index <= JobStatus.inProgress.index;

  String _dateLine(Strings s) {
    final now = DateTime.now();
    final day = formatDay(s.lang, _job.slot);
    final isToday =
        _job.slot.year == now.year &&
        _job.slot.month == now.month &&
        _job.slot.day == now.day;
    return isToday ? '${s['today']}, $day' : day;
  }

  String _timeLine() {
    String p(int n) => n.toString().padLeft(2, '0');
    return '${p(_job.slot.hour)}:${p(_job.slot.minute)}';
  }

  bool get _hasOpen =>
      _estimates.any((e) => e.status == EstimateStatus.proposed);

  @override
  void initState() {
    super.initState();
    _loadEstimates();
  }

  Future<void> _loadEstimates() async {
    if (_job.status.index < JobStatus.arrived.index) return;
    try {
      final l = await widget.api.estimates(_job.id);
      if (mounted) setState(() => _estimates = l);
    } catch (_) {
      // the list is informational; actions still reach the server and report their own errors
    }
    try {
      final p = await widget.api.photos(_job.id);
      if (mounted) {
        setState(
          () => _photos = p
              .where((x) => x.status == PhotoStatus.uploaded)
              .toList(),
        );
      }
    } catch (_) {
      // counts are informational only
    }
  }

  String _label(Strings s, JobAction a) => s[a.name];

  /// B2: opens a platform-mediated call session; the dialog never shows a phone number.
  Future<void> _callCustomer() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() => _busy = true);
    CallSession? session;
    try {
      session = await widget.api.requestCall(_job.id);
    } catch (_) {
      session = null;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('job-call-dialog'),
        title: Text(s['callCustomer']),
        content: Text(
          session == null
              ? s['callFailed']
              : '${session.customerName ?? s['customer']}\n${s['callMockNote']}',
          key: const Key('job-call-message'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(s['close']),
          ),
        ],
      ),
    );
  }

  Future<void> _openDirections() async {
    const channel = MethodChannel('kz.zangar.zangar_pro/directions');
    try {
      // The exact customer point wins; the street text is the fallback for orders without one.
      await channel.invokeMethod<void>('openDirections', {
        'street': _job.street.trim(),
        'latitude': _job.latitude,
        'longitude': _job.longitude,
      });
      return;
    } on PlatformException {
      // Android could not open a supported application.
    } on MissingPluginException {
      // Directions are available through Android intents.
    }
    if (!mounted) return;
    final s = Strings.of(context);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s['directionsFailed'])));
  }

  Future<void> _run(JobAction action) async {
    if (_busy) return; // one request at a time: a double tap must not send the action twice
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await widget.api.act(_job.id, action);
      if (!mounted) return;
      if (result is JobHandedBack) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s['handedBack'])));
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _job = result as Job;
        _busy = false;
        if (action == JobAction.complete) _justCompleted = true;
      });
      _loadEstimates();
    } on JobsApiException catch (e) {
      if (!mounted) return;
      if (e.estimatePending) {
        _loadEstimates();
        setState(() {
          _busy = false;
          _message = s['pricePending'];
        });
        return;
      }
      if (e.invalidState || e.notFound) {
        // someone else changed the job (business reassigned or cancelled it): reload the truth
        try {
          final fresh = (await widget.api.list()).where((j) => j.id == _job.id);
          if (!mounted) return;
          if (fresh.isEmpty) {
            Navigator.of(context).pop();
            return;
          }
          setState(() {
            _job = fresh.first;
            _busy = false;
            _message = s['actionStale'];
          });
          return;
        } catch (_) {
          // fall through to the generic failure
        }
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = s['actionFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = s['actionFailed'];
      });
    }
  }

  Future<void> _confirmDecline() async {
    final s = Strings.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s['declineTitle']),
        content: Text(s['declineBody']),
        actions: [
          TextButton(
            key: const Key('decline-back'),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s['cancel']),
          ),
          TextButton(
            key: const Key('decline-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s['declineConfirm']),
          ),
        ],
      ),
    );
    if (yes == true) await _run(JobAction.decline);
  }

  Future<void> _propose() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EstimateEditorScreen(
          api: widget.api,
          jobId: _job.id,
          initialTitle: _job.serviceTitle,
          orderNumber: _job.orderNumber,
        ),
      ),
    );
    if (sent == true) await _loadEstimates();
  }

  Future<void> _confirmThenRun(JobAction action) async {
    final s = Strings.of(context);
    final (titleKey, bodyKey) = switch (action) {
      JobAction.accept => ('confirmAcceptTitle', 'confirmAcceptBody'),
      JobAction.depart => ('confirmDepartTitle', 'confirmDepartBody'),
      JobAction.arrive => ('confirmArriveTitle', 'confirmArriveBody'),
      JobAction.start => ('confirmStartTitle', 'confirmStartBody'),
      JobAction.complete => ('confirmCompleteTitle', 'confirmCompleteBody'),
      JobAction.decline => ('declineTitle', 'declineBody'),
    };
    final approvedTotal = _estimates
        .where((e) => e.status == EstimateStatus.approved)
        .fold<int>(0, (a, e) => a + e.amountTenge);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s[titleKey]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s[bodyKey]),
            if (action == JobAction.complete) ...[
              const SizedBox(height: ZSpace.sm),
              _JobFact(
                icon: Icons.photo_library_outlined,
                value:
                    '${s['photosBefore']}: ${_photos.where((p) => p.kind == PhotoKind.before).length}',
              ),
              const SizedBox(height: ZSpace.xs),
              _JobFact(
                icon: Icons.photo_library_outlined,
                value:
                    '${s['photosAfter']}: ${_photos.where((p) => p.kind == PhotoKind.after).length}',
              ),
              if (approvedTotal > 0) ...[
                const SizedBox(height: ZSpace.xs),
                _JobFact(
                  icon: Icons.request_quote_outlined,
                  value:
                      '${s['approvedEstimateTotal']}: ${ProKit.money(approvedTotal)}',
                ),
              ],
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const Key('dialog-cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s['cancel']),
          ),
          FilledButton(
            key: const Key('action-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s['confirm']),
          ),
        ],
      ),
    );
    if (yes == true) await _run(action);
  }

  Future<void> _reportProblem() async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ProblemSheet(api: widget.api, jobId: _job.id),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Strings.of(context)['requestSent'])),
      );
    }
  }

  Future<void> _requestReschedule() async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RescheduleSheet(api: widget.api, job: _job),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Strings.of(context)['requestSent'])),
      );
    }
  }

  Future<void> _withdraw(Estimate e) async {
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.api.withdraw(_job.id, e.id);
    } catch (_) {
      if (mounted) _message = s['priceFailed'];
    }
    await _loadEstimates();
    if (mounted) setState(() => _busy = false);
  }

  /// Status banner of the estimate card (refs 43/44/45): amber while waiting for the customer,
  /// mint when approved, rose when rejected. Withdrawn estimates keep the plain card.
  Widget _estimateBanner(BuildContext context, Estimate e) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (Color bg, IconData icon, Color fg, String title, String body) =
        switch (e.status) {
          EstimateStatus.proposed => (
            dark ? const Color(0xFF3A2E12) : const Color(0xFFFEF3C7),
            Icons.schedule,
            const Color(0xFFD97706),
            s['estWaitingTitle'],
            s['estWaitingBody'],
          ),
          EstimateStatus.approved => (
            dark ? ProPalette.tileDark : const Color(0xFFD9F2E4),
            Icons.check_circle,
            z.primary,
            s['estApprovedTitle'],
            s['estApprovedBody'],
          ),
          EstimateStatus.rejected => (
            dark ? const Color(0xFF3A1A20) : const Color(0xFFFDE6E4),
            Icons.cancel,
            z.danger,
            s['estRejectedTitle'],
            s['rejectedHint'],
          ),
          EstimateStatus.withdrawn => (
            Colors.transparent,
            Icons.info_outline,
            z.muted,
            '',
            '',
          ),
        };
    if (e.status == EstimateStatus.withdrawn) return const SizedBox.shrink();
    return Container(
      key: Key('estimate-banner-${e.id}'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: dark ? 0.12 : 0.75),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: fg, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(fontSize: 13.5, color: z.ink, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _doneScreen(Strings s) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 58,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: const ProBrandRow(),
      ),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          const SizedBox(height: ZSpace.lg),
          Center(
            child: Icon(
              Icons.check_circle,
              key: const Key('job-done-icon'),
              size: 96,
              color: z.primary,
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['jobDoneTitle'],
            key: const Key('job-done-title'),
            textAlign: TextAlign.center,
            style: t.headlineSmall,
          ),
          const SizedBox(height: ZSpace.sm),
          Text(
            s['jobDoneBody'],
            textAlign: TextAlign.center,
            style: t.bodyMedium?.copyWith(color: z.muted),
          ),
          const SizedBox(height: ZSpace.lg),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: ProPalette.tile(
                          Theme.of(context).brightness == Brightness.dark,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.build_outlined,
                        size: 28,
                        color: z.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _job.orderNumber == null
                                ? _job.serviceTitle
                                : s['orderNumberTitle'].replaceAll(
                                    '{n}',
                                    _job.orderNumber!,
                                  ),
                            style: t.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_job.orderNumber != null)
                            Text(
                              _job.serviceTitle,
                              style: t.bodyMedium?.copyWith(color: z.muted),
                            ),
                        ],
                      ),
                    ),
                    ProStatusPill(
                      status: JobStatus.completed,
                      label: statusLabel(s, JobStatus.completed),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                _JobFact(icon: Icons.location_on_outlined, value: _job.address),
                const SizedBox(height: ZSpace.xs),
                _JobFact(
                  icon: Icons.schedule,
                  value: formatWhen(s.lang, _job.slot),
                ),
                if (_estimates.any(
                  (e) => e.status == EstimateStatus.approved,
                )) ...[
                  const SizedBox(height: ZSpace.sm),
                  Divider(color: z.outline.withValues(alpha: 0.6)),
                  const SizedBox(height: ZSpace.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s['doneTotalLabel'],
                          style: t.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        ProKit.money(
                          _estimates
                              .where((e) => e.status == EstimateStatus.approved)
                              .fold<int>(0, (a, e) => a + e.amountTenge),
                        ),
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: z.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          FilledButton(
            key: const Key('job-done-orders'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(s['toOrders']),
          ),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton(
            key: const Key('job-done-home'),
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            child: Text(s['toHome']),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (_justCompleted) return _doneScreen(s);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final actions = _job.nextActions;
    final next = actions
        .where((action) => action != JobAction.decline)
        .firstOrNull;
    final canDecline = actions.contains(JobAction.decline);
    final hasRejected = _estimates.any(
      (e) => e.status == EstimateStatus.rejected,
    );
    final approvedTotal = _estimates
        .where((e) => e.status == EstimateStatus.approved)
        .fold<int>(0, (a, e) => a + e.amountTenge);
    final approvedEstimate = _estimates
        .where((e) => e.status == EstimateStatus.approved)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 58,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: const ProBrandRow(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        children: [
          Row(
            children: [
              const BackButton(
                key: Key('job-back'),
                style: ButtonStyle(iconSize: WidgetStatePropertyAll(28)),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s['jobDetails'],
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_job.status == JobStatus.cancelled)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.md),
              child: ZCard(
                key: const Key('job-cancelled-banner'),
                child: Row(
                  children: [
                    Icon(Icons.cancel_outlined, color: z.danger),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s['cancelledTitle'],
                            style: t.titleSmall?.copyWith(color: z.danger),
                          ),
                          Text(s['cancelledBody'], style: t.bodyMedium),
                          if (_job.cancelReasonCategory != null)
                            Text(
                              '${s['cancelCategoryTitle']}: ${s['cancelCategory_${_job.cancelReasonCategory}']}',
                              key: const Key('job-cancel-category'),
                              style: t.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_job.status != JobStatus.accepted &&
              _job.status != JobStatus.completed &&
              _job.status != JobStatus.cancelled) ...[
            _StatusBanner(status: _job.status, s: s),
            const SizedBox(height: ZSpace.sm),
          ],
          if (_job.status != JobStatus.assigned &&
              _job.status != JobStatus.cancelled) ...[
            _JobProgress(status: _job.status, strings: s),
            const SizedBox(height: ZSpace.sm),
          ],
          _JobRefCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _job.orderNumber == null
                              ? _job.serviceTitle
                              : s['orderNumberTitle'].replaceAll(
                                  '{n}',
                                  _job.orderNumber!,
                                ),
                          key: const Key('job-order-number'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: z.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Flexible(
                        child: ProStatusPill(
                          key: const Key('job-status'),
                          status: _job.status,
                          label: statusLabel(s, _job.status),
                          big: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: z.outline.withValues(alpha: 0.5)),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: ProPalette.tile(dark),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          Icons.handyman_outlined,
                          color: z.primary,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          _job.serviceTitle,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: z.ink,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _SubCard(
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        color: z.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _dateLine(s),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: z.ink,
                                height: 1.25,
                              ),
                            ),
                            Text(
                              _timeLine(),
                              style: TextStyle(
                                fontSize: 15,
                                color: z.muted,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _SubCard(
                  child: InkWell(
                    key: const Key('job-map-open'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => JobMapScreen(
                          job: _job,
                          onDirections: _openDirections,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            color: z.primary,
                            size: 28,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              _job.address,
                              key: const Key('job-address'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: z.ink,
                                height: 1.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right, color: z.muted, size: 26),
                        ],
                      ),
                    ),
                  ),
                ),
                if ((_job.status == JobStatus.accepted ||
                        _job.status == JobStatus.enRoute) &&
                    _job.street.trim().isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('job-directions'),
                      onPressed: _openDirections,
                      icon: const Icon(Icons.directions_outlined),
                      label: Text(s['openDirections']),
                    ),
                  ),
                if (_job.customerName != null) ...[
                  const SizedBox(height: 10),
                  _SubCard(
                    child: Row(
                      children: [
                        Icon(Icons.person_outline, color: z.primary, size: 28),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s['customer'],
                                style: TextStyle(
                                  fontSize: 14,
                                  color: z.muted,
                                  height: 1.2,
                                ),
                              ),
                              Text(
                                _job.customerName!,
                                key: const Key('job-customer'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: z.ink,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_callable) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            key: const Key('job-call'),
                            tooltip: s['callCustomer'],
                            onPressed: _busy ? null : _callCustomer,
                            icon: Icon(
                              Icons.call_outlined,
                              color: z.primary,
                              size: 26,
                            ),
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              backgroundColor: ProPalette.tile(dark),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (_job.note != null && _job.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _SubCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.description_outlined,
                          color: z.primary,
                          size: 28,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s['jobDescriptionTitle'],
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: z.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _job.note!,
                                style: TextStyle(
                                  fontSize: 15,
                                  color: z.ink,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_job.materialsNeeded) ...[
                  const SizedBox(height: 10),
                  _SubCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.layers_outlined, color: z.primary, size: 28),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s['materialsTitle'],
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: z.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _job.note != null &&
                                        _job.note!.trim().isNotEmpty
                                    ? _job.note!
                                    : s['materialsClarify'],
                                style: TextStyle(
                                  fontSize: 15,
                                  color: z.ink,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_priceStage || _estimates.isNotEmpty) ...[
            const SizedBox(height: ZSpace.md),
            Text(s['priceTitle'], style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            if (_estimates.isEmpty)
              Text(
                s['noEstimates'],
                style: t.bodyMedium?.copyWith(color: z.muted),
              ),
            for (final e in _estimates)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: ZCard(
                  key: Key('estimate-${e.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _estimateBanner(context, e),
                      if (e.status != EstimateStatus.withdrawn)
                        const SizedBox(height: ZSpace.sm),
                      Text(
                        '${e.kind == EstimateKind.extra ? s['kindExtra'] : s['kindEstimate']}: ${e.title}',
                        style: t.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ProKit.money(e.amountTenge),
                              style: t.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (e.lines.isNotEmpty)
                            Text(
                              s['estItemsCount'].replaceAll(
                                '{n}',
                                '${e.lines.length}',
                              ),
                              style: t.bodyMedium?.copyWith(color: z.muted),
                            ),
                        ],
                      ),
                      if (e.note != null && e.note!.isNotEmpty)
                        Text(
                          e.note!,
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      for (final l in e.lines)
                        Text(
                          '${l.title} — ${l.qty} ${l.unit} × ${ProKit.money(l.unitPriceTenge)} = ${ProKit.money(l.totalTenge)}',
                          key: Key('estimate-line-${e.id}-${l.id ?? l.title}'),
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      const SizedBox(height: ZSpace.sm),
                      ZStatusBadge(
                        kind: switch (e.status) {
                          EstimateStatus.proposed => ZStatusKind.pending,
                          EstimateStatus.approved => ZStatusKind.success,
                          EstimateStatus.rejected => ZStatusKind.declined,
                          EstimateStatus.withdrawn => ZStatusKind.neutral,
                        },
                        label: s['pS${e.status.name}'],
                      ),
                      if (e.status == EstimateStatus.proposed)
                        TextButton(
                          key: Key('withdraw-${e.id}'),
                          onPressed: _busy ? null : () => _withdraw(e),
                          child: Text(s['withdraw']),
                        ),
                    ],
                  ),
                ),
              ),
            if (_priceStage && !_hasOpen && hasRejected)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: Text(
                  s['rejectedHint'],
                  style: t.bodyMedium?.copyWith(color: z.danger),
                ),
              ),
            if (_priceStage && !_hasOpen)
              OutlinedButton(
                key: const Key('propose-price'),
                onPressed: _busy ? null : _propose,
                child: Text(
                  hasRejected ? s['newEstimateAfterReject'] : s['proposePrice'],
                ),
              ),
          ],
          if (_job.status == JobStatus.inProgress) ...[
            const SizedBox(height: ZSpace.md),
            ZCard(
              key: const Key('final-report'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s['finalReportTitle'], style: t.titleMedium),
                  const SizedBox(height: ZSpace.sm),
                  _JobFact(
                    icon: Icons.photo_library_outlined,
                    value:
                        '${s['photosBefore']}: ${_photos.where((p) => p.kind == PhotoKind.before).length}',
                  ),
                  const SizedBox(height: ZSpace.xs),
                  _JobFact(
                    icon: Icons.photo_library_outlined,
                    value:
                        '${s['photosAfter']}: ${_photos.where((p) => p.kind == PhotoKind.after).length}',
                  ),
                  if (approvedEstimate != null &&
                      approvedEstimate.lines.isNotEmpty) ...[
                    const SizedBox(height: ZSpace.sm),
                    // Ref 53: completed works checklist from the approved estimate lines.
                    if (approvedEstimate.lines.any(
                      (l) => l.kind == EstimateLineKind.service,
                    )) ...[
                      Text(
                        s['doneWorksTitle'],
                        style: t.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: ZSpace.xs),
                      for (final l in approvedEstimate.lines)
                        if (l.kind == EstimateLineKind.service)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  size: 18,
                                  color: z.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(l.title)),
                                Text(
                                  '${l.qty} ${l.unit}',
                                  style: t.bodySmall?.copyWith(
                                    color: z.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                    if (approvedEstimate.lines.any(
                      (l) => l.kind == EstimateLineKind.material,
                    )) ...[
                      const SizedBox(height: ZSpace.xs),
                      Text(
                        s['doneMaterialsTitle'],
                        style: t.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: ZSpace.xs),
                      for (final l in approvedEstimate.lines)
                        if (l.kind == EstimateLineKind.material)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Expanded(child: Text(l.title)),
                                Text(
                                  '${l.qty} ${l.unit}',
                                  style: t.bodySmall?.copyWith(
                                    color: z.muted,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  ProKit.money(l.totalTenge),
                                  style: t.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                    const SizedBox(height: ZSpace.xs),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: ProPalette.tile(dark),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s['doneTotalLabel'],
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: z.ink,
                              ),
                            ),
                          ),
                          Text(
                            ProKit.money(approvedTotal),
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: z.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (approvedTotal > 0) ...[
                    const SizedBox(height: ZSpace.xs),
                    _JobFact(
                      icon: Icons.request_quote_outlined,
                      value: '${s['approvedEstimateTotal']}: ${ProKit.money(approvedTotal)}',
                    ),
                  ],
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    s['reportNote'],
                    style: t.bodySmall?.copyWith(color: z.muted),
                  ),
                ],
              ),
            ),
          ],
          if (_job.status == JobStatus.assigned ||
              _job.status == JobStatus.accepted ||
              _job.status == JobStatus.enRoute ||
              _job.status == JobStatus.arrived ||
              _job.status == JobStatus.inProgress) ...[
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_job.status == JobStatus.assigned ||
                      _job.status == JobStatus.accepted) ...[
                    OutlinedButton.icon(
                      key: const Key('job-reschedule-request'),
                      onPressed: _busy ? null : _requestReschedule,
                      icon: const Icon(Icons.date_range_outlined),
                      label: Text(s['requestReschedule']),
                    ),
                    const SizedBox(height: ZSpace.sm),
                  ],
                  OutlinedButton.icon(
                    key: const Key('job-problem-report'),
                    onPressed: _busy ? null : _reportProblem,
                    icon: const Icon(Icons.warning_amber_outlined),
                    label: Text(s['reportProblem']),
                  ),
                ],
              ),
            ),
          ],
          if (_job.status.index >= JobStatus.arrived.index) ...[
            const SizedBox(height: ZSpace.md),
            PhotosSection(
              jobId: _job.id,
              status: _job.status,
              api: widget.api,
              picker: _picker,
              uploader: _uploader,
            ),
          ],
        ],
      ),
      bottomNavigationBar: actions.isEmpty && _message == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(ZSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_message != null)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: actions.isEmpty ? 0 : ZSpace.sm,
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _message!,
                            key: const Key('job-message'),
                            style: t.bodyMedium?.copyWith(
                              color: z.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    if (actions.isNotEmpty)
                      LayoutBuilder(
                        builder: (context, bounds) {
                          final primary = next == null
                              ? null
                              : FilledButton(
                                  key: Key('action-${next.name}'),
                                  onPressed: _busy
                                      ? null
                                      : () => _confirmThenRun(next),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size.fromHeight(52),
                                    backgroundColor: const Color(0xFF028156),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(26),
                                    ),
                                    textStyle: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  child: Text(
                                    _busy ? '…' : _label(s, next),
                                    textAlign: TextAlign.center,
                                  ),
                                );
                          final decline = canDecline
                              ? OutlinedButton(
                                  key: const Key('action-decline'),
                                  onPressed: _busy ? null : _confirmDecline,
                                  child: Text(
                                    s['decline'],
                                    textAlign: TextAlign.center,
                                  ),
                                )
                              : null;
                          if (primary != null &&
                              decline != null &&
                              bounds.maxWidth >= 280 &&
                              MediaQuery.textScalerOf(context).scale(16) <=
                                  20) {
                            return Row(
                              children: [
                                Expanded(child: decline),
                                const SizedBox(width: ZSpace.sm),
                                Expanded(child: primary),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ?primary,
                              if (primary != null && decline != null)
                                const SizedBox(height: ZSpace.sm),
                              ?decline,
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// White reference card (20dp radius) over the page background; theme-aware surface.
/// Outlined inner card of the reference (16dp radius, hairline border) inside the big white card.
class _SubCard extends StatelessWidget {
  const _SubCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: z.outline.withValues(alpha: 0.55)),
      ),
      child: child,
    );
  }
}

class _JobRefCard extends StatelessWidget {
  const _JobRefCard({
    required this.child,
    this.padding = const EdgeInsets.all(ZSpace.md),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(24),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _JobFact extends StatelessWidget {
  const _JobFact({required this.icon, required this.value});
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = ZangarColors.of(context);
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(ZSpace.sm),
          ),
          child: Icon(icon, size: 20, color: colors.onPrimaryContainer),
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: Text(value)),
      ],
    );
  }
}

/// Horizontal five-step progress of refs 29/33 (Принят → В пути → На месте → В работе → Завершён).
class _JobProgress extends StatelessWidget {
  const _JobProgress({required this.status, required this.strings});

  final JobStatus status;
  final Strings strings;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final steps = JobStatus.values
        .where((s) => s != JobStatus.cancelled)
        .skip(1)
        .toList();
    final icons = {
      JobStatus.accepted: Icons.check,
      JobStatus.enRoute: Icons.directions_car_filled,
      JobStatus.arrived: Icons.location_on,
      JobStatus.inProgress: Icons.build,
      JobStatus.completed: Icons.check,
    };
    return Container(
      key: const Key('job-progress'),
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < steps.length; i++)
            Expanded(
              child: Semantics(
                key: Key('job-step-${steps[i].name}'),
                selected: steps[i] == status,
                child: Column(
                  children: [
                    SizedBox(
                      height: 30,
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 3,
                              color: i == 0
                                  ? Colors.transparent
                                  : (steps[i].index <= status.index
                                        ? z.primary
                                        : z.outline),
                            ),
                          ),
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: steps[i].index <= status.index
                                  ? z.primary
                                  : z.card,
                              border: Border.all(
                                color: steps[i].index <= status.index
                                    ? z.primary
                                    : z.outline,
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              steps[i].index < status.index
                                  ? Icons.check
                                  : icons[steps[i]],
                              size: 16,
                              color: steps[i].index <= status.index
                                  ? Colors.white
                                  : z.muted,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 3,
                              color: i == steps.length - 1
                                  ? Colors.transparent
                                  : (steps[i].index < status.index
                                        ? z.primary
                                        : z.outline),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      statusLabel(strings, steps[i]),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.2,
                        color: steps[i].index > status.index
                            ? z.muted
                            : z.primary,
                        fontWeight: steps[i] == status
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Soft banner above the job card (refs 21/29/31/33): what the job is waiting for right now.
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status, required this.s});
  final JobStatus status;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (IconData icon, String title, String body) = switch (status) {
      JobStatus.assigned => (
        Icons.event_available_outlined,
        s['bnAssignedT'],
        s['bnAssignedB'],
      ),
      JobStatus.enRoute => (
        Icons.directions_car_filled,
        statusLabel(s, status),
        s['bnEnRouteB'],
      ),
      JobStatus.arrived => (
        Icons.location_on,
        statusLabel(s, status),
        s['bnArrivedB'],
      ),
      _ => (Icons.play_arrow_rounded, s['bnWorkT'], s['bnWorkB']),
    };
    final tint = dark ? ProPalette.tileDark : const Color(0xFFDDF4E6);
    final hero = status == JobStatus.arrived;
    final working = status == JobStatus.inProgress;
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 340;
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Container(
            key: const Key('job-banner'),
            clipBehavior: Clip.antiAlias,
            padding: EdgeInsets.all(hero ? 14 : 12),
            decoration: BoxDecoration(
              color: hero ? null : tint,
              gradient: hero
                  ? LinearGradient(colors: [tint, tint.withValues(alpha: 0.35)])
                  : null,
              borderRadius: BorderRadius.circular(hero ? 24 : 16),
            ),
            child: Stack(
              children: [
                if (hero && wide)
                  const Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: 120,
                    child: ProHouseIllustration(),
                  ),
                Row(
                  children: [
                    Container(
                      width: hero ? 64 : 46,
                      height: hero ? 64 : 46,
                      decoration: BoxDecoration(
                        color: z.primary,
                        shape: (status == JobStatus.assigned || working)
                            ? BoxShape.rectangle
                            : BoxShape.circle,
                        borderRadius: (status == JobStatus.assigned || working)
                            ? BorderRadius.circular(12)
                            : null,
                      ),
                      child: Icon(
                        icon,
                        color: Colors.white,
                        size: hero ? 36 : 26,
                      ),
                    ),
                    SizedBox(width: hero ? 16 : 12),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: hero && wide ? 100 : 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: hero ? 26 : 18,
                                fontWeight: FontWeight.w800,
                                color: z.ink,
                                height: 1.2,
                              ),
                            ),
                            Text(
                              body,
                              style: TextStyle(
                                fontSize: hero ? 15 : 14,
                                color: z.ink.withValues(alpha: 0.75),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (working && wide)
                      // The elapsed-time chip of ref 33: the Pro contract has no work start time, so it shows an honest placeholder.
                      Container(
                        key: const Key('job-timer'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF173325)
                              : const Color(0xFFCFEBDD),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.timer_outlined,
                              size: 20,
                              color: z.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '--:--:--',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: z.primary,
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
        );
      },
    );
  }
}

/// Records a problem on the job for the company (support request + audit event on the server).
class _ProblemSheet extends StatefulWidget {
  const _ProblemSheet({required this.api, required this.jobId});
  final JobsApi api;
  final String jobId;

  @override
  State<_ProblemSheet> createState() => _ProblemSheetState();
}

class _ProblemSheetState extends State<_ProblemSheet> {
  String _reason = 'materials';
  final _comment = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final s = Strings.of(context);
    final comment = _comment.text.trim();
    if (comment.length < 5) {
      setState(() => _error = s['messageTooShort']);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.problemReport(
        widget.jobId,
        reasonCode: _reason,
        comment: comment,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['requestFailed'];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          ZSpace.md,
          ZSpace.md,
          ZSpace.md,
          ZSpace.md + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['problemTitle'], style: t.titleMedium),
              const SizedBox(height: ZSpace.sm),
              Text(s['problemReason'], style: t.titleSmall),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (v) => setState(() => _reason = v ?? _reason),
                child: Column(
                  children: [
                    for (final code in const [
                      'materials',
                      'volume',
                      'access',
                      'other',
                    ])
                      RadioListTile<String>(
                        key: Key('problem-reason-$code'),
                        value: code,
                        title: Text(s['reason_$code']),
                      ),
                  ],
                ),
              ),
              TextField(
                key: const Key('problem-comment'),
                controller: _comment,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: s['problemComment'],
                  errorText: _error,
                ),
              ),
              const SizedBox(height: ZSpace.md),
              FilledButton(
                key: const Key('problem-send'),
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? '…' : s['sendRequest']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks the company to move the visit; the company decides via its normal reschedule flow.
class _RescheduleSheet extends StatefulWidget {
  const _RescheduleSheet({required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<_RescheduleSheet> {
  late DateTime _date = DateTime(
    widget.job.slot.year,
    widget.job.slot.month,
    widget.job.slot.day,
  ).add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  final _reason = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  String _iso() {
    String p(int n) => n.toString().padLeft(2, '0');
    return '${_date.year}-${p(_date.month)}-${p(_date.day)}T${p(_time.hour)}:${p(_time.minute)}:00+05:00';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(now)
          ? _date
          : now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.rescheduleRequest(
        widget.job.id,
        requestedSlotIso: _iso(),
        reason: _reason.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['requestFailed'];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          ZSpace.md,
          ZSpace.md,
          ZSpace.md,
          ZSpace.md + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['rescheduleTitle'], style: t.titleMedium),
              const SizedBox(height: ZSpace.sm),
              Text(
                '${s['currentWhen']}: ${formatWhen(s.lang, widget.job.slot)}',
                style: t.bodyMedium,
              ),
              const SizedBox(height: ZSpace.md),
              Text(s['rescheduleNewWhen'], style: t.titleSmall),
              const SizedBox(height: ZSpace.xs),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('reschedule-date'),
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: Text(formatWhen(s.lang, _date)),
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('reschedule-time'),
                      onPressed: _pickTime,
                      icon: const Icon(Icons.schedule),
                      label: Text(_time.format(context)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              TextField(
                key: const Key('reschedule-reason'),
                controller: _reason,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: s['rescheduleReason'],
                  errorText: _error,
                ),
              ),
              const SizedBox(height: ZSpace.md),
              FilledButton(
                key: const Key('reschedule-send'),
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? '…' : s['sendRequest']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
