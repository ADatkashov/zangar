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
import 'job_fact.dart';
import 'job_problem_screen.dart';
import 'job_reschedule_screen.dart';
import 'job_status.dart' show statusLabel;
import 'photos_section.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'job_cards.dart';
import 'job_progress.dart';
import 'job_status_banner.dart';
import 'job_client_screen.dart';
import 'job_done_medallion.dart';
import 'job_final_report_screen.dart';
import 'job_decline_screen.dart';
import 'job_action_screen.dart';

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

  String _timeLine() => formatTimeRange(_job.slot, _job.slotEnd);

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

  Future<String?> _thumbUrl(String photoId) async {
    try {
      return await widget.api.photoViewUrl(_job.id, photoId);
    } catch (_) {
      return null;
    }
  }

  /// Refs 46/52: one entry row per photo kind; opens its dedicated screen and
  /// refreshes the counts (final-report card included) on return.
  Future<void> _openPhotoKind(PhotoKind kind) async {
    await openPhotoKindScreen(
      context,
      job: _job,
      kind: kind,
      api: widget.api,
      picker: _picker,
      uploader: _uploader,
    );
    if (mounted) await _loadEstimates();
  }

  Widget _photoKindRow(Strings s, ZangarColors z, bool dark, PhotoKind kind) {
    final mine = _photos
        .where((p) => p.kind == kind && p.status == PhotoStatus.uploaded)
        .toList();
    final icon = switch (kind) {
      PhotoKind.before => Icons.photo_camera_outlined,
      PhotoKind.after => Icons.photo_library_outlined,
      PhotoKind.evidence => Icons.fact_check_outlined,
    };
    return InkWell(
      key: Key('photo-kind-${kind.name}'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openPhotoKind(kind),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: ProPalette.tile(dark),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: z.primary, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s['photoKind_${kind.name}'],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: z.ink,
                      height: 1.25,
                    ),
                  ),
                  Text(
                    s['photoCountN'].replaceAll('{n}', '${mine.length}'),
                    style: TextStyle(fontSize: 13, color: z.muted),
                  ),
                ],
              ),
            ),
            for (final p in mine.take(3)) ...[
              const SizedBox(width: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: FutureBuilder<String?>(
                  future: _thumbUrl(p.id),
                  builder: (context, snap) {
                    final url = snap.data;
                    if (url == null || url.isEmpty) {
                      return Container(
                        width: 36,
                        height: 36,
                        color: ProPalette.tile(dark),
                      );
                    }
                    return Image.network(
                      url,
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 36,
                        height: 36,
                        color: ProPalette.tile(dark),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: z.muted, size: 22),
          ],
        ),
      ),
    );
  }

  /// Ref 34: the customer sub-card opens the dedicated about-the-customer screen.
  Future<void> _openClient() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobClientScreen(api: widget.api, job: _job),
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

  /// Applies a successful action result coming back from the confirm screen (refs 22/28/30/32)
  /// or from the inline complete dialog: the server answer replaces the local job wholesale.
  void _applyActionResult(Object result, JobAction action) {
    final s = Strings.of(context);
    if (result is JobHandedBack) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s['handedBack'])));
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _job = result as Job;
      if (action == JobAction.complete) _justCompleted = true;
    });
    _loadEstimates();
  }

  /// Shared failure path for inline actions and confirm-screen actions (refs 22/28/30/32):
  /// a stale job (409) reloads the server state instead of pretending the action worked.
  Future<void> _handleActionError(JobsApiException e) async {
    final s = Strings.of(context);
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
  }

  /// Ref 23: declining is a full screen with a required reason (the backend stores
  /// reason+comment on the decline audit event, API 1.57.0).
  Future<void> _confirmDecline() async {
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => JobDeclineScreen(api: widget.api, job: _job),
      ),
    );
    if (!mounted || result == null) return;
    if (result is JobsApiException) {
      await _handleActionError(result);
      return;
    }
    _applyActionResult(result, JobAction.decline);
  }

  /// Ref 21: a fresh assignment as one single card — order header, client row,
  /// date/address facts, a map strip opening the route screen, description, and the
  /// accept/decline actions inside the card (no bottom bar; the status banner stays).
  Widget _assignedCard(Strings s, TextTheme t, ZangarColors z, bool dark) {
    final job = _job;
    void openMap() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobMapScreen(
          job: job,
          onDirections: _openDirections,
          onCall: _callCustomer,
        ),
      ),
    );
    Widget fact(
      IconData icon,
      String label,
      String value, {
      Key? valueKey,
      Widget? trailing,
      VoidCallback? onTap,
      Key? tapKey,
    }) {
      final row = Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: z.primary, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
                  Text(
                    value,
                    key: valueKey,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: z.ink,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: ZSpace.sm),
              trailing,
            ],
          ],
        ),
      );
      if (onTap == null) return row;
      return InkWell(
        key: tapKey,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: row,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    job.orderNumber == null
                        ? job.serviceTitle
                        : s['orderNumberTitle'].replaceAll(
                            '{n}',
                            job.orderNumber!,
                          ),
                    key: const Key('job-order-number'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: z.ink,
                    ),
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                Flexible(
                  child: ProStatusPill(
                    key: const Key('job-status'),
                    status: job.status,
                    label: statusLabel(s, job.status),
                    big: true,
                  ),
                ),
              ],
            ),
            if (job.orderNumber != null) ...[
              const SizedBox(height: 2),
              Text(
                job.serviceTitle,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: z.ink,
                  height: 1.25,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: z.outline.withValues(alpha: 0.5)),
        if (job.customerName != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.person, color: z.primary, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.customerName!,
                        key: const Key('job-customer'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      Text(
                        s['customer'],
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  key: const Key('job-call'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: _busy ? null : _callCustomer,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ProPalette.tile(dark),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.call_outlined,
                      color: z.primary,
                      size: 24,
                    ),
                  ),
                ),
                // The mock's chat circle has no consumer↔Pro chat contract.
              ],
            ),
          ),
        fact(
          Icons.calendar_today_outlined,
          s['dateAndTime'],
          formatSlotRange(s.lang, job.slot, job.slotEnd),
        ),
        fact(
          Icons.location_on_outlined,
          s['addressShort'],
          job.address,
          valueKey: const Key('job-address'),
          trailing: Icon(Icons.chevron_right, color: z.muted, size: 24),
          onTap: openMap,
          tapKey: const Key('job-map-open'),
        ),
        const SizedBox(height: 12),
        InkWell(
          key: const Key('job-map-strip'),
          borderRadius: BorderRadius.circular(14),
          onTap: openMap,
          child: Container(
            height: 104,
            decoration: BoxDecoration(
              color: ProPalette.tile(dark),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(
              children: [
                Center(
                  child: Icon(Icons.location_on, color: z.primary, size: 44),
                ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: z.card,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_outlined, color: z.primary, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          s['openOnMap'],
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: z.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (job.note != null && job.note!.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.description_outlined, color: z.primary, size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['jobDescriptionTitle'],
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                      Text(
                        job.note!,
                        style: t.bodyLarge?.copyWith(
                          fontSize: 15.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: ZSpace.md),
        FilledButton(
          key: const Key('action-accept'),
          onPressed: _busy ? null : () => _confirmThenRun(JobAction.accept),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            backgroundColor: const Color(0xFF028156),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: t.labelLarge?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: Text(s['accept']),
        ),
        const SizedBox(height: ZSpace.sm),
        OutlinedButton(
          key: const Key('action-decline'),
          onPressed: _busy ? null : _confirmDecline,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: z.primary,
            side: BorderSide(color: z.primary.withValues(alpha: 0.5)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(s['decline']),
        ),
      ],
    );
  }

  Future<void> _propose() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EstimateEditorScreen(
          api: widget.api,
          jobId: _job.id,
          initialTitle: _job.serviceTitle,
          orderNumber: _job.orderNumber,
          job: _job,
          onCall: _callCustomer,
          onDirections: _openDirections,
        ),
      ),
    );
    if (sent == true) await _loadEstimates();
  }

  Future<void> _confirmThenRun(JobAction action) async {
    // Every action is a full screen, not a dialog: refs 22/28/30/32 via
    // JobActionScreen, decline via _confirmDecline (ref 23, wave 8) and
    // complete via the final report (ref 53) into its confirmation (ref 54, wave 11).
    if (action == JobAction.decline) {
      await _confirmDecline();
      return;
    }
    if (action == JobAction.complete) {
      await _loadEstimates(); // the report shows the server's estimate/photo truth
      if (!mounted) return;
      final result = await Navigator.of(context).push<Object>(
        MaterialPageRoute<Object>(
          builder: (_) => JobFinalReportScreen(
            api: widget.api,
            job: _job,
            estimates: _estimates,
            photos: _photos,
          ),
        ),
      );
      if (!mounted || result == null) return;
      if (result is JobsApiException) {
        await _handleActionError(result);
        return;
      }
      _applyActionResult(result, action);
      return;
    }
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => JobActionScreen(
          api: widget.api,
          job: _job,
          action: action,
          onDecline: action == JobAction.accept ? _confirmDecline : null,
          onCall: _callCustomer,
          onDirections: _openDirections,
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result is JobsApiException) {
      await _handleActionError(result);
      return;
    }
    _applyActionResult(result, action);
  }

  Future<void> _reportProblem() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => JobProblemScreen(api: widget.api, job: _job),
      ),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Strings.of(context)['requestSent'])),
      );
    }
  }

  Future<void> _requestReschedule() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => JobRescheduleScreen(api: widget.api, job: _job),
      ),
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
    final (
      Color bg,
      IconData icon,
      Color fg,
      String title,
      String body,
    ) = switch (e.status) {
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
          const Center(child: JobDoneMedallion(key: Key('job-done-icon'))),
          const SizedBox(height: ZSpace.md),
          Text(
            s['jobDoneTitle'],
            key: const Key('job-done-title'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: z.ink,
              height: 1.2,
            ),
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
                    Container(
                      key: const Key('job-done-pill'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: ProPalette.tile(
                          Theme.of(context).brightness == Brightness.dark,
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check, color: z.primary, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            s['donePill'],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: z.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                JobFact(icon: Icons.location_on_outlined, value: _job.address),
                const SizedBox(height: ZSpace.xs),
                JobFact(
                  icon: Icons.calendar_today_outlined,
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
          FilledButton.icon(
            key: const Key('job-done-orders'),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.format_list_bulleted, size: 22),
            label: Text(s['toOrders']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: const Color(0xFF028156),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: t.labelLarge?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton.icon(
            key: const Key('job-done-home'),
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            icon: const Icon(Icons.home_outlined, size: 22),
            label: Text(s['toHome']),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              foregroundColor: z.ink,
              side: BorderSide(color: z.outline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: t.labelLarge?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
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
                  _job.status == JobStatus.assigned
                      ? s['jobDetailsNew']
                      : s['jobDetails'],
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
            JobStatusBanner(
              status: _job.status,
              s: s,
              startedAt: _job.startedAt,
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          if (_job.status != JobStatus.assigned &&
              _job.status != JobStatus.cancelled) ...[
            JobProgress(
              status: _job.status,
              strings: s,
              stepTimes: {
                if (_job.acceptedAt != null)
                  JobStatus.accepted: _job.acceptedAt!,
                if (_job.enRouteAt != null) JobStatus.enRoute: _job.enRouteAt!,
                if (_job.arrivedAt != null) JobStatus.arrived: _job.arrivedAt!,
                if (_job.startedAt != null)
                  JobStatus.inProgress: _job.startedAt!,
              },
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          if (_job.status == JobStatus.enRoute) ...[
            // Ref 29: the route map panel under the stepper (a pin tile opening
            // the real route screen; the mock's live route line and ETA chip
            // need a device-location leg the job contract does not carry).
            InkWell(
              key: const Key('job-map-strip'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => JobMapScreen(
                    job: _job,
                    onDirections: _openDirections,
                    onCall: _callCustomer,
                  ),
                ),
              ),
              child: Container(
                height: 104,
                decoration: BoxDecoration(
                  color: ProPalette.tile(dark),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Icon(
                        Icons.location_on,
                        color: z.primary,
                        size: 44,
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: z.card,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.map_outlined,
                              color: z.primary,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              s['openOnMap'],
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: z.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          JobRefCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            // Ref 21: a fresh assignment is one single card (client/date/address/map/
            // description + in-card actions); lifecycle states keep the multi-card layout.
            child: _job.status == JobStatus.assigned
                ? _assignedCard(s, t, z, dark)
                : Column(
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
                      Divider(
                        height: 1,
                        color: z.outline.withValues(alpha: 0.5),
                      ),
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
                      JobSubCard(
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
                      JobSubCard(
                        child: InkWell(
                          key: const Key('job-map-open'),
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => JobMapScreen(
                                job: _job,
                                onDirections: _openDirections,
                                onCall: _callCustomer,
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
                                Icon(
                                  Icons.chevron_right,
                                  color: z.muted,
                                  size: 26,
                                ),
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
                        JobSubCard(
                          key: const Key('job-customer-card'),
                          onTap: _openClient,
                          child: Row(
                            children: [
                              Icon(
                                Icons.person_outline,
                                color: z.primary,
                                size: 28,
                              ),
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
                      if (_job.note != null &&
                          _job.note!.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        JobSubCard(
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
                        JobSubCard(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.layers_outlined,
                                color: z.primary,
                                size: 28,
                              ),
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
                  JobFact(
                    icon: Icons.photo_library_outlined,
                    value:
                        '${s['photosBefore']}: ${_photos.where((p) => p.kind == PhotoKind.before).length}',
                  ),
                  const SizedBox(height: ZSpace.xs),
                  JobFact(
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
                                  style: t.bodySmall?.copyWith(color: z.muted),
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
                                  style: t.bodySmall?.copyWith(color: z.muted),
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
                    JobFact(
                      icon: Icons.request_quote_outlined,
                      value:
                          '${s['approvedEstimateTotal']}: ${ProKit.money(approvedTotal)}',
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
            // Refs 46/52: photo evidence opens per-kind dedicated screens
            // (capturing/uploading there); this card shows the counts and
            // thumbnails like the ref-33 photo strip.
            ZCard(
              key: const Key('job-photos-entry'),
              child: Column(
                children: [
                  for (var i = 0; i < PhotoKind.values.length; i++) ...[
                    if (i > 0) Divider(color: z.outline.withValues(alpha: 0.5)),
                    _photoKindRow(s, z, dark, PhotoKind.values[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: actions.isEmpty && _message == null
          ? null
          : _job.status == JobStatus.assigned && _message == null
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
                    if (actions.isNotEmpty && _job.status != JobStatus.assigned)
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
