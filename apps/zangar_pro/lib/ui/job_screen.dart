import 'dart:math' as math;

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
import 'job_card.dart' show hhmm, relativeDay;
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
        builder: (_) => _ClientScreen(api: widget.api, job: _job),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(s['handedBack'])));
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
        builder: (_) => _DeclineScreen(api: widget.api, job: _job),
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
                    child: Icon(Icons.call_outlined, color: z.primary, size: 24),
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
                        style: t.bodyLarge?.copyWith(fontSize: 15.5, height: 1.35),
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
    // _ConfirmActionScreen, decline via _confirmDecline (ref 23, wave 8) and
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
          builder: (_) => _FinalReportScreen(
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
        builder: (_) => _ConfirmActionScreen(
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
        builder: (_) => _ProblemScreen(api: widget.api, job: _job),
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
        builder: (_) => _RescheduleScreen(api: widget.api, job: _job),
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
          const Center(child: _DoneMedallion(key: Key('job-done-icon'))),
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
                _JobFact(icon: Icons.location_on_outlined, value: _job.address),
                const SizedBox(height: ZSpace.xs),
                _JobFact(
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
            _StatusBanner(status: _job.status, s: s, startedAt: _job.startedAt),
            const SizedBox(height: ZSpace.sm),
          ],
          if (_job.status != JobStatus.assigned &&
              _job.status != JobStatus.cancelled) ...[
            _JobProgress(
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
            const SizedBox(height: ZSpace.sm),
          ],
          _JobRefCard(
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
                    key: const Key('job-customer-card'),
                    onTap: _openClient,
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
            // Refs 46/52: photo evidence opens per-kind dedicated screens
            // (capturing/uploading there); this card shows the counts and
            // thumbnails like the ref-33 photo strip.
            ZCard(
              key: const Key('job-photos-entry'),
              child: Column(
                children: [
                  for (var i = 0; i < PhotoKind.values.length; i++) ...[
                    if (i > 0)
                      Divider(color: z.outline.withValues(alpha: 0.5)),
                    _photoKindRow(s, z, dark, PhotoKind.values[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar:
          actions.isEmpty && _message == null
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
                    if (actions.isNotEmpty &&
                        _job.status != JobStatus.assigned)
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
  const _SubCard({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: z.outline.withValues(alpha: 0.55)),
      ),
      child: onTap == null
          ? child
          : InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: child,
            ),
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
  const _JobProgress({
    required this.status,
    required this.strings,
    this.stepTimes = const {},
  });

  final JobStatus status;
  final Strings strings;

  /// When each step happened (refs 29/31/33 show the time under completed
  /// steps); empty on older servers without the timestamps.
  final Map<JobStatus, DateTime> stepTimes;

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
                    if (stepTimes[steps[i]] != null)
                      Text(
                        steps[i] == JobStatus.inProgress
                            ? '${strings['stepFrom']} ${hhmm(stepTimes[steps[i]]!)}'
                            : hhmm(stepTimes[steps[i]]!),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          color: z.muted,
                          height: 1.2,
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
/// Elapsed working time for the ref-33 chip: «00:12:34» from startedAt, or the
/// honest placeholder on older servers that do not send the field.
String _elapsedLabel(DateTime? startedAt) {
  if (startedAt == null) return '--:--:--';
  var d = DateTime.now().difference(startedAt);
  if (d.isNegative) d = Duration.zero;
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(d.inHours)}:${p(d.inMinutes % 60)}:${p(d.inSeconds % 60)}';
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status, required this.s, this.startedAt});
  final JobStatus status;
  final Strings s;
  final DateTime? startedAt;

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
                      // The elapsed-time chip of ref 33: live from startedAt (API 1.70.0),
                      // recomputed on rebuild (no periodic ticker - pumpAndSettle safety);
                      // the honest placeholder remains on older servers without the field.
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
                              _elapsedLabel(startedAt),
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

/// Ref 35: report a problem on site as a full screen (order card, rose banner, reason
/// radio cards, comment with a 0/500 counter). Photo attach is not wired for Pro problem
/// reports on the backend (the endpoint creates the support request server-side), so the
/// mock's photo row is deliberately absent rather than a dead button.
class _ProblemScreen extends StatefulWidget {
  const _ProblemScreen({required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<_ProblemScreen> createState() => _ProblemScreenState();
}

class _ProblemScreenState extends State<_ProblemScreen> {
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
        widget.job.id,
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
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final job = widget.job;
    return Scaffold(
      appBar: AppBar(title: Text(s['problemScreenTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: ProPalette.tile(dark),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.build_outlined,
                        color: z.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.orderNumber == null
                                ? job.serviceTitle
                                : s['orderNumberTitle'].replaceAll(
                                    '{n}',
                                    job.orderNumber!,
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (job.orderNumber != null)
                            Text(
                              job.serviceTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodyMedium?.copyWith(color: z.muted),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ProStatusPill(
                      status: job.status,
                      label: statusLabel(s, job.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                _JobFact(
                  icon: Icons.calendar_today_outlined,
                  value: formatSlotRange(s.lang, job.slot, job.slotEnd),
                ),
                const SizedBox(height: ZSpace.xs),
                _JobFact(
                  icon: Icons.location_on_outlined,
                  value: job.address,
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF3A1A20) : const Color(0xFFFDE6E4),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: z.danger,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.error_outline,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['problemTitle'],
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
                        s['problemBannerBody'],
                        style: TextStyle(
                          fontSize: 13.5,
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
          const SizedBox(height: ZSpace.md),
          Text(
            s['problemReason'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          for (final code in const [
            'materials',
            'volume',
            'technical',
            'access',
            'other',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: InkWell(
                key: Key('problem-reason-$code'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _reason = code),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _reason == code
                        ? z.primary.withValues(alpha: 0.08)
                        : z.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _reason == code
                          ? z.primary
                          : z.outline.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _reason == code
                                ? z.primary
                                : z.outline,
                            width: 2,
                          ),
                        ),
                        child: _reason == code
                            ? Center(
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: z.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(s['reason_$code'])),
                    ],
                  ),
                ),
              ),
            ),
          Text(
            s['problemComment'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          TextField(
            key: const Key('problem-comment'),
            controller: _comment,
            maxLines: 3,
            maxLength: 500,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: s['problemCommentHint'],
              errorText: _error,
              counterText: '',
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_comment.text.length}/500',
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton.icon(
            key: const Key('problem-send'),
            onPressed: _busy ? null : _submit,
            icon: const Icon(Icons.send, size: 20),
            label: Text(_busy ? '…' : s['sendRequest']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          FilledButton(
            key: const Key('problem-cancel'),
            onPressed: () => Navigator.pop(context, false),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: z.skeleton,
              foregroundColor: z.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(s['cancelAction']),
          ),
        ],
      ),
    );
  }
}

/// Ref 36: ask the company to move the visit, as a full screen (order card with the
/// current slot, new date/time picker rows, reason with a 0/200 counter). The company
/// decides through its normal reschedule flow; this only records the request.
class _RescheduleScreen extends StatefulWidget {
  const _RescheduleScreen({required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<_RescheduleScreen> createState() => _RescheduleScreenState();
}

class _RescheduleScreenState extends State<_RescheduleScreen> {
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

  Widget _pickerRow(
    BuildContext context,
    Key key,
    IconData icon,
    String label,
    String value,
    VoidCallback onTap,
  ) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: z.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: z.outline.withValues(alpha: 0.6)),
        ),
        child: Row(
          children: [
            Icon(icon, color: z.primary, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: t.bodySmall?.copyWith(color: z.muted),
                  ),
                  Text(
                    value,
                    style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: z.muted, size: 24),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final job = widget.job;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s['rescheduleTitle']),
            Text(
              s['rescheduleSubtitle'],
              style: t.bodyMedium?.copyWith(color: z.muted),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: z.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.build,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.orderNumber == null
                                ? job.serviceTitle
                                : s['orderNumberTitle'].replaceAll(
                                    '{n}',
                                    job.orderNumber!,
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (job.orderNumber != null)
                            Text(
                              job.serviceTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ProStatusPill(
                      status: job.status,
                      label: statusLabel(s, job.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                _JobFact(
                  icon: Icons.location_on_outlined,
                  value: job.address,
                ),
                const SizedBox(height: ZSpace.xs),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 20,
                      color: z.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s['currentWhen']}:',
                            style: t.bodySmall?.copyWith(color: z.muted),
                          ),
                          Text(
                            formatSlotRange(s.lang, job.slot, job.slotEnd),
                            style: t.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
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
          const SizedBox(height: ZSpace.md),
          Text(
            s['rescheduleNewWhen'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          _pickerRow(
            context,
            const Key('reschedule-date'),
            Icons.calendar_month_outlined,
            s['rescheduleNewDate'],
            relativeDay(s, _date),
            _pickDate,
          ),
          const SizedBox(height: ZSpace.sm),
          _pickerRow(
            context,
            const Key('reschedule-time'),
            Icons.schedule,
            s['rescheduleNewTime'],
            _time.format(context),
            _pickTime,
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['rescheduleReason'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          TextField(
            key: const Key('reschedule-reason'),
            controller: _reason,
            maxLines: 2,
            maxLength: 200,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              errorText: _error,
              counterText: '',
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_reason.text.length}/200',
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton.icon(
            key: const Key('reschedule-send'),
            onPressed: _busy ? null : _submit,
            icon: const Icon(Icons.send, size: 20),
            label: Text(_busy ? '…' : s['sendRequest']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          FilledButton(
            key: const Key('reschedule-cancel'),
            onPressed: () => Navigator.pop(context, false),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: z.skeleton,
              foregroundColor: z.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(s['cancelAction']),
          ),
        ],
      ),
    );
  }
}

/// Ref 34: about the customer as a dedicated screen. The avatar is the masked-name
/// initials (there is no customer photo API and no fake people); the call goes through
/// the platform session (B2), the map button opens the existing route screen.
/// «Написать» from the mock is absent: there is no consumer↔Pro chat contract.
class _ClientScreen extends StatefulWidget {
  const _ClientScreen({required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<_ClientScreen> createState() => _ClientScreenState();
}

class _ClientScreenState extends State<_ClientScreen> {
  bool _busy = false;

  Future<void> _call() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() => _busy = true);
    CallSession? session;
    try {
      session = await widget.api.requestCall(widget.job.id);
    } catch (_) {
      session = null;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('client-call-dialog'),
        title: Text(s['callCustomer']),
        content: Text(
          session == null
              ? s['callFailed']
              : '${session.customerName ?? s['customer']}\n${s['callMockNote']}',
          key: const Key('client-call-message'),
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
      await channel.invokeMethod<void>('openDirections', {
        'street': widget.job.street.trim(),
        'latitude': widget.job.latitude,
        'longitude': widget.job.longitude,
      });
      return;
    } on PlatformException {
      // Android could not open a supported application.
    } on MissingPluginException {
      // Directions are available through Android intents.
    }
    if (!mounted) return;
    final s = Strings.of(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(s['directionsFailed'])));
  }

  void _openMap() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          JobMapScreen(
            job: widget.job,
            onDirections: _openDirections,
            onCall: _call,
          ),
    ),
  );

  String _initials(String? name) {
    if (name == null || name.trim().isEmpty) return '';
    return name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final job = widget.job;
    final initials = _initials(job.customerName);
    return Scaffold(
      appBar: AppBar(title: Text(s['clientTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: ProPalette.tile(dark),
                        shape: BoxShape.circle,
                      ),
                      child: initials.isEmpty
                          ? Icon(
                              Icons.person,
                              color: z.primary,
                              size: 34,
                            )
                          : Center(
                              child: Text(
                                initials,
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: z.primary,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.customerName ?? s['customer'],
                            key: const Key('client-name'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            s['customer'],
                            style: t.bodyMedium?.copyWith(color: z.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.md),
                FilledButton.icon(
                  key: const Key('client-call'),
                  onPressed: _busy ? null : _call,
                  icon: const Icon(Icons.call_outlined, size: 20),
                  label: Text(s['callCustomer']),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: ProPalette.tile(dark),
                    foregroundColor: z.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Row(
              children: [
                Icon(Icons.location_on_outlined, color: z.primary, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['clientAddressTitle'],
                        style: t.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(job.address, style: t.bodyLarge),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  key: const Key('client-map'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: _openMap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: ProPalette.tile(dark),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: z.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          s['onMap'],
                          style: TextStyle(
                            fontSize: 14,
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
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.assignment_outlined,
                      color: z.primary,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      s['clientOrderInfo'],
                      style: t.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ProStatusPill(
                      status: job.status,
                      label: statusLabel(s, job.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.xs),
                _JobFact(
                  icon: Icons.build_outlined,
                  value: job.serviceTitle,
                ),
                const SizedBox(height: ZSpace.xs),
                _JobFact(
                  icon: Icons.calendar_today_outlined,
                  value: '${relativeDay(s, job.slot)} · ${hhmm(job.slot)}',
                ),
                if (job.note != null && job.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: ZSpace.sm),
                  Text(
                    s['clientComment'],
                    style: t.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: ZSpace.xs),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: z.skeleton.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(job.note!, style: t.bodyMedium),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Refs 22/28/30/32: action confirmations as full screens (were AlertDialogs).
/// The screen performs the action itself and pops the server result back to the job
/// screen, which applies it through the same outcome handling as inline actions.
/// Documented gaps vs the mocks: no service category or price on ProJob (accept card),
/// no slot end time (start-only values), no route distance here (the route screen
/// computes it from the device location), no chat button (no consumer↔Pro chat),
/// and the van illustrations are icon placeholders (no licensed illustration asset).
/// Ref 55 medallion: a pale disc with a bold green check and short rays around it.
class _DoneMedallion extends StatelessWidget {
  const _DoneMedallion({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return CustomPaint(
      size: const Size(160, 140),
      painter: _DoneMedallionPainter(z.primary),
    );
  }
}

class _DoneMedallionPainter extends CustomPainter {
  const _DoneMedallionPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rayPaint = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    // Upper and side ticks only, as in the mock (nothing below the disc).
    for (final deg in const [-165.0, -140.0, -115.0, -85.0, -55.0, -25.0, 0.0]) {
      final rad = deg * math.pi / 180;
      final dir = Offset(math.cos(rad), math.sin(rad));
      canvas.drawLine(
        center + dir * 60,
        center + dir * 72,
        rayPaint,
      );
    }
    canvas.drawCircle(center, 52, Paint()..color = color.withValues(alpha: 0.18));
    final check = Path()
      ..moveTo(center.dx - 26, center.dy + 4)
      ..lineTo(center.dx - 8, center.dy + 22)
      ..lineTo(center.dx + 30, center.dy - 26);
    canvas.drawPath(
      check,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_DoneMedallionPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// One before/after photo group of refs 53/54: a label pill, the first uploaded
/// photo of the group when the server hands out a view URL (an icon tile
/// otherwise - the photo list itself is metadata only) and a count badge.
Widget _photoGroup(
  BuildContext context,
  Strings s,
  String label,
  int count,
  Future<String?> url,
) {
  final z = ZangarColors.of(context);
  final dark = Theme.of(context).brightness == Brightness.dark;
  Widget placeholder() => Center(
    child: Icon(Icons.photo_library_outlined, color: z.primary, size: 34),
  );
  return Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: ProPalette.tile(dark),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: z.primary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 104,
            color: ProPalette.tile(dark),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FutureBuilder<String?>(
                  future: url,
                  builder: (context, snap) {
                    final u = snap.data;
                    if (u == null || u.isEmpty) return placeholder();
                    return Image.network(
                      u,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => placeholder(),
                    );
                  },
                ),
                if (count > 0)
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.photo_library_outlined,
                            color: Colors.white,
                            size: 12,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            s['photoCountN'].replaceAll('{n}', '$count'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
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
      ],
    ),
  );
}

/// Ref 53: the final report as a full screen - order facts, the approved
/// estimate's works/materials checklist, before/after photo groups and the
/// approved total. The mock's master-comment card has no contract field (the
/// completion action carries no comment) and is omitted, not filled with the
/// customer's booking note. Continues to the completion confirmation (ref 54),
/// whose result (server job or error) is popped straight back to the job screen.
class _FinalReportScreen extends StatefulWidget {
  const _FinalReportScreen({
    required this.api,
    required this.job,
    required this.estimates,
    required this.photos,
  });
  final JobsApi api;
  final Job job;
  final List<Estimate> estimates;
  final List<JobPhoto> photos;

  @override
  State<_FinalReportScreen> createState() => _FinalReportScreenState();
}

class _FinalReportScreenState extends State<_FinalReportScreen> {
  late final Future<String?> _beforeUrl = _urlFor(PhotoKind.before);
  late final Future<String?> _afterUrl = _urlFor(PhotoKind.after);

  Future<String?> _urlFor(PhotoKind kind) async {
    final first = widget.photos
        .where((p) => p.kind == kind && p.status == PhotoStatus.uploaded)
        .firstOrNull;
    if (first == null) return null;
    try {
      return await widget.api.photoViewUrl(widget.job.id, first.id);
    } catch (_) {
      return null;
    }
  }

  Future<void> _continue() async {
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => _CompleteConfirmScreen(
          api: widget.api,
          job: widget.job,
          estimates: widget.estimates,
          photos: widget.photos,
        ),
      ),
    );
    if (!mounted || result == null) return;
    Navigator.pop(context, result);
  }

  Widget _sectionTitle(
    BuildContext context,
    IconData icon,
    String title,
    ZangarColors z,
  ) {
    return Row(
      children: [
        Icon(icon, color: z.primary, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: z.ink,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final job = widget.job;
    final approved = widget.estimates
        .where((e) => e.status == EstimateStatus.approved)
        .toList();
    final approvedTotal = approved.fold<int>(
      0,
      (a, e) => a + e.amountTenge,
    );
    final serviceLines = [
      for (final e in approved)
        for (final l in e.lines)
          if (l.kind == EstimateLineKind.service) l,
    ];
    final materialLines = [
      for (final e in approved)
        for (final l in e.lines)
          if (l.kind == EstimateLineKind.material) l,
    ];
    final beforeCount = widget.photos
        .where(
          (p) =>
              p.kind == PhotoKind.before && p.status == PhotoStatus.uploaded,
        )
        .length;
    final afterCount = widget.photos
        .where(
          (p) =>
              p.kind == PhotoKind.after && p.status == PhotoStatus.uploaded,
        )
        .length;
    final orderTitle = job.orderNumber == null
        ? job.serviceTitle
        : s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!);

    Widget factRow(IconData icon, String value) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: z.muted, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(value, style: t.bodyMedium)),
          ],
        ),
      );
    }

    final children = <Widget>[
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.build_outlined, color: z.primary, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        orderTitle,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      Text(
                        job.serviceTitle,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // The pill shows the real server status; the mock's «Выполнен»
                // would claim a completion the server has not recorded yet.
                ProStatusPill(
                  status: job.status,
                  label: statusLabel(s, job.status),
                ),
              ],
            ),
            factRow(
              Icons.calendar_today_outlined,
              formatSlotRange(s.lang, job.slot, job.slotEnd),
            ),
            factRow(Icons.location_on_outlined, job.address),
          ],
        ),
      ),
    ];

    if (serviceLines.isNotEmpty) {
      children.add(const SizedBox(height: ZSpace.md));
      children.add(
        ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(
                context,
                Icons.check_circle,
                s['doneWorksTitle'],
                z,
              ),
              const SizedBox(height: ZSpace.sm),
              for (final l in serviceLines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(Icons.check_box, color: z.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(l.title, style: t.bodyMedium)),
                      Text(
                        '${l.qty} ${l.unit}',
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    children.add(const SizedBox(height: ZSpace.md));
    children.add(
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              context,
              Icons.photo_library_outlined,
              s['photosTitle'],
              z,
            ),
            const SizedBox(height: ZSpace.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _photoGroup(
                  context,
                  s,
                  s['photosBefore'],
                  beforeCount,
                  _beforeUrl,
                ),
                const SizedBox(width: ZSpace.sm),
                _photoGroup(
                  context,
                  s,
                  s['photosAfter'],
                  afterCount,
                  _afterUrl,
                ),
              ],
            ),
            if (approved.isEmpty) ...[
              const SizedBox(height: ZSpace.sm),
              Text(
                s['reportNote'],
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
            ],
          ],
        ),
      ),
    );

    if (materialLines.isNotEmpty) {
      children.add(const SizedBox(height: ZSpace.md));
      children.add(
        ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(
                context,
                Icons.layers_outlined,
                s['doneMaterialsTitle'],
                z,
              ),
              const SizedBox(height: ZSpace.sm),
              for (final l in materialLines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(child: Text(l.title, style: t.bodyMedium)),
                      Text(
                        '${l.qty} ${l.unit}',
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                      const SizedBox(width: 12),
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
          ),
        ),
      );
    }

    if (approvedTotal > 0) {
      children.add(const SizedBox(height: ZSpace.md));
      children.add(
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(s['finalReportTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: children,
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            key: const Key('final-continue'),
            onPressed: _continue,
            icon: const Icon(Icons.arrow_forward, size: 22),
            label: Text(s['finalContinue']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: ProKit.ctaOf(context),
              foregroundColor: ProKit.onCtaOf(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: t.labelLarge?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ref 54: completion confirmation as a full screen - order card with the
/// «К завершению» stage pill, a work summary (service + approved total; the
/// mock's execution-duration row has no timestamps in the contract and is
/// omitted), the result photo groups and an amber warning. Performs the
/// complete action itself and pops the server result back, like
/// [_ConfirmActionScreen].
class _CompleteConfirmScreen extends StatefulWidget {
  const _CompleteConfirmScreen({
    required this.api,
    required this.job,
    required this.estimates,
    required this.photos,
  });
  final JobsApi api;
  final Job job;
  final List<Estimate> estimates;
  final List<JobPhoto> photos;

  @override
  State<_CompleteConfirmScreen> createState() => _CompleteConfirmScreenState();
}

class _CompleteConfirmScreenState extends State<_CompleteConfirmScreen> {
  bool _busy = false;
  late final Future<String?> _beforeUrl = _urlFor(PhotoKind.before);
  late final Future<String?> _afterUrl = _urlFor(PhotoKind.after);

  Future<String?> _urlFor(PhotoKind kind) async {
    final first = widget.photos
        .where((p) => p.kind == kind && p.status == PhotoStatus.uploaded)
        .firstOrNull;
    if (first == null) return null;
    try {
      return await widget.api.photoViewUrl(widget.job.id, first.id);
    } catch (_) {
      return null;
    }
  }

  Future<void> _confirm() async {
    if (_busy) return; // one request at a time: a double tap must not send twice
    setState(() => _busy = true);
    try {
      final result = await widget.api.act(widget.job.id, JobAction.complete);
      if (!mounted) return;
      Navigator.pop(context, result);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      Navigator.pop(context, e);
    } catch (_) {
      if (!mounted) return;
      Navigator.pop(context, const JobsApiException(0, 'offline'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final job = widget.job;
    final approvedTotal = widget.estimates
        .where((e) => e.status == EstimateStatus.approved)
        .fold<int>(0, (a, e) => a + e.amountTenge);
    final beforeCount = widget.photos
        .where(
          (p) =>
              p.kind == PhotoKind.before && p.status == PhotoStatus.uploaded,
        )
        .length;
    final afterCount = widget.photos
        .where(
          (p) =>
              p.kind == PhotoKind.after && p.status == PhotoStatus.uploaded,
        )
        .length;
    final orderTitle = job.orderNumber == null
        ? job.serviceTitle
        : s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!);

    Widget tile(IconData icon) {
      return Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: ProPalette.tile(dark),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: z.primary, size: 26),
      );
    }

    Widget summaryRow(IconData icon, String text, {bool boldValue = false}) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          children: [
            Icon(icon, color: z.primary, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: boldValue ? FontWeight.w700 : FontWeight.w400,
                  color: z.ink,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s['completeScreenTitle'],
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                tile(Icons.assignment_turned_in_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        orderTitle,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      Text(
                        job.serviceTitle,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  key: const Key('complete-pill'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    s['completePill'],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: z.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['completeSummaryTitle'],
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
                summaryRow(Icons.build_outlined, job.serviceTitle),
                if (approvedTotal > 0)
                  summaryRow(
                    Icons.payments_outlined,
                    '${s['finalTotalLabel']}: ${ProKit.money(approvedTotal)}',
                  ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${s['photosResultTitle']} (${beforeCount + afterCount})',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: ZSpace.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _photoGroup(
                      context,
                      s,
                      s['photosBefore'],
                      beforeCount,
                      _beforeUrl,
                    ),
                    const SizedBox(width: ZSpace.sm),
                    _photoGroup(
                      context,
                      s,
                      s['photosAfter'],
                      afterCount,
                      _afterUrl,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Container(
            key: const Key('complete-warning'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF3A2E12) : const Color(0xFFFFF3D6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_outlined,
                  color: dark ? const Color(0xFFFFC94D) : const Color(0xFFB7791F),
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['completeWarningTitle'],
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: z.ink,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s['confirmCompleteBody'],
                        style: t.bodyMedium?.copyWith(color: z.ink),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('action-confirm'),
                onPressed: _busy ? null : _confirm,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  backgroundColor: ProKit.ctaOf(context),
                  foregroundColor: ProKit.onCtaOf(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: t.labelLarge?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(_busy ? '…' : s['completeConfirmButton']),
              ),
              const SizedBox(height: ZSpace.sm),
              OutlinedButton(
                key: const Key('complete-cancel'),
                onPressed: _busy ? null : () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: z.ink,
                  side: BorderSide(color: z.outline),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(s['cancelVerb']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfirmActionScreen extends StatefulWidget {
  const _ConfirmActionScreen({
    required this.api,
    required this.job,
    required this.action,
    this.onDecline,
    this.onCall,
    this.onDirections,
  });
  final JobsApi api;
  final Job job;
  final JobAction action;
  final VoidCallback? onDecline;
  final VoidCallback? onCall;
  final Future<void> Function()? onDirections;

  @override
  State<_ConfirmActionScreen> createState() => _ConfirmActionScreenState();
}

class _ConfirmActionScreenState extends State<_ConfirmActionScreen> {
  bool _busy = false;

  Future<void> _confirm() async {
    if (_busy) return; // one request at a time: a double tap must not send twice
    setState(() => _busy = true);
    try {
      final result = await widget.api.act(widget.job.id, widget.action);
      if (!mounted) return;
      Navigator.pop(context, result);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      Navigator.pop(context, e);
    } catch (_) {
      if (!mounted) return;
      Navigator.pop(context, const JobsApiException(0, 'offline'));
    }
  }

  void _openMap() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JobMapScreen(
        job: widget.job,
        onDirections: widget.onDirections ?? () {},
        onCall: widget.onCall,
      ),
    ),
  );

  Widget _fact(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    Widget? trailing,
  }) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: z.primary, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
                Text(value, style: t.bodyLarge),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }

  Widget _illustration(BuildContext context, IconData mainIcon, IconData pinIcon) {
    final z = ZangarColors.of(context);
    return Container(
      width: double.infinity,
      height: 132,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            z.primary.withValues(alpha: 0.06),
            z.primary.withValues(alpha: 0.16),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(mainIcon, color: z.primary, size: 64),
          const SizedBox(width: 28),
          Icon(pinIcon, color: z.primary, size: 44),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, IconData icon) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: ProPalette.tile(dark),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(icon, color: z.primary, size: 30),
    );
  }

  Widget _primaryButton(
    BuildContext context,
    Key key,
    IconData icon,
    String label,
  ) {
    return FilledButton.icon(
      key: key,
      onPressed: _busy ? null : _confirm,
      icon: Icon(icon, size: 22),
      label: Text(_busy ? '…' : label),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: ProKit.ctaOf(context),
        foregroundColor: ProKit.onCtaOf(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _cancelButton(BuildContext context, Key key, String label) {
    final z = ZangarColors.of(context);
    return FilledButton(
      key: key,
      onPressed: _busy ? null : () => Navigator.pop(context),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: z.skeleton,
        foregroundColor: z.ink,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final job = widget.job;
    final (
      String title,
      String? subtitle,
      IconData confirmIcon,
      String confirmLabel,
    ) = switch (widget.action) {
      JobAction.accept => (
        s['assignedTitle'],
        s['assignedBody'],
        Icons.check,
        s['accept'],
      ),
      JobAction.depart => (
        s['departScreenTitle'],
        s['departQuestion'],
        Icons.play_arrow,
        s['departConfirmButton'],
      ),
      JobAction.arrive => (
        s['arriveScreenTitle'],
        null,
        Icons.location_on_outlined,
        s['arriveConfirmButton'],
      ),
      JobAction.start => (
        s['startScreenTitle'],
        null,
        Icons.play_arrow,
        s['startConfirmButton'],
      ),
      _ => (s['confirm'], null, Icons.check, s['confirm']),
    };
    final orderTitle = job.orderNumber == null
        ? job.serviceTitle
        : s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!);

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.action == JobAction.accept) ...[
          _tile(context, Icons.plumbing),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.action == JobAction.accept)
                Text(orderTitle, style: t.bodyMedium?.copyWith(color: z.muted)),
              Text(
                widget.action == JobAction.accept
                    ? job.serviceTitle
                    : orderTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: z.ink,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ProStatusPill(status: job.status, label: statusLabel(s, job.status)),
      ],
    );

    Widget mapIconButton(Key key) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: _openMap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: ProPalette.tile(dark),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.map_outlined, color: z.primary, size: 22),
        ),
      );
    }

    Widget mapChip(Key key, IconData icon, String label) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: _openMap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: ProPalette.tile(dark),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: z.primary, size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: z.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget clientRow() {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            Icon(Icons.person_outline, color: z.primary, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s['customer'],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: z.ink,
                      height: 1.25,
                    ),
                  ),
                  Text(job.customerName!, style: t.bodyLarge),
                ],
              ),
            ),
            if (widget.onCall != null)
              InkWell(
                key: const Key('confirm-call'),
                borderRadius: BorderRadius.circular(14),
                onTap: widget.onCall,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.call_outlined, color: z.primary, size: 24),
                ),
              ),
          ],
        ),
      );
    }

    final children = <Widget>[];
    if (subtitle != null) {
      children.add(
        Text(
          subtitle,
          style: widget.action == JobAction.depart
              ? t.bodyLarge?.copyWith(fontSize: 17)
              : t.bodyMedium?.copyWith(color: z.muted),
          textAlign: widget.action == JobAction.depart
              ? TextAlign.center
              : TextAlign.start,
        ),
      );
      children.add(const SizedBox(height: ZSpace.md));
    }
    if (widget.action == JobAction.depart) {
      children.add(_illustration(context, Icons.directions_car, Icons.location_on));
      children.add(const SizedBox(height: ZSpace.md));
    }
    if (widget.action == JobAction.arrive) {
      children.add(_illustration(context, Icons.directions_car, Icons.flag));
      children.add(const SizedBox(height: ZSpace.md));
    }

    Widget card(List<Widget> cardChildren) => ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: cardChildren,
      ),
    );
    Widget hairline() => Divider(
      height: 17,
      color: z.outline.withValues(alpha: 0.55),
    );

    if (widget.action == JobAction.accept) {
      final facts = <Widget>[
        header,
        hairline(),
        _fact(
          context,
          Icons.location_on_outlined,
          s['clientAddressLabel'],
          job.address,
          trailing: Icon(Icons.chevron_right, color: z.muted, size: 24),
        ),
        _fact(
          context,
          Icons.calendar_today_outlined,
          s['dateAndTime'],
          formatSlotRange(s.lang, job.slot, job.slotEnd),
        ),
        // No price field exists on ProJob: the mock's «от … ₸» pill is omitted, not invented.
        if (job.note != null && job.note!.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.description_outlined, color: z.primary, size: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['clientComment'],
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: z.skeleton.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(job.note!, style: t.bodyMedium),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ];
      children.add(card(facts));
    } else if (widget.action == JobAction.start) {
      children.add(
        card([
          header,
          const SizedBox(height: ZSpace.sm),
          _JobProgress(status: job.status, strings: s),
        ]),
      );
      children.add(const SizedBox(height: ZSpace.md));
      children.add(
        card([
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _tile(context, Icons.handyman_outlined),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['taskTitle'],
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: z.ink,
                        height: 1.25,
                      ),
                    ),
                    if (job.note != null && job.note!.trim().isNotEmpty)
                      Text(job.note!, style: t.bodyLarge),
                  ],
                ),
              ),
            ],
          ),
          _fact(
            context,
            Icons.location_on_outlined,
            s['clientAddressLabel'],
            job.address,
            trailing: mapChip(
              const Key('confirm-open-map'),
              Icons.navigation_outlined,
              s['onMap'],
            ),
          ),
          if (job.customerName != null) clientRow(),
          _fact(
            context,
            Icons.calendar_today_outlined,
            s['plannedTime'],
            formatSlotRange(s.lang, job.slot, job.slotEnd),
          ),
          // The single note field already appears as the task text above;
          // the mock's separate «Примечание клиента» block is not duplicated.
        ]),
      );
    } else {
      // Depart / arrive share address + planned-time facts (refs 28/30).
      final facts = <Widget>[
        header,
        hairline(),
        _fact(
          context,
          Icons.location_on_outlined,
          s['clientAddressLabel'],
          job.address,
          trailing: widget.action == JobAction.arrive
              ? mapIconButton(const Key('confirm-open-map'))
              : null,
        ),
        _fact(
          context,
          Icons.calendar_today_outlined,
          s['plannedTime'],
          formatSlotRange(s.lang, job.slot, job.slotEnd),
        ),
        if (widget.action == JobAction.depart)
          _fact(
            context,
            Icons.route_outlined,
            s['distanceAndTime'],
            '',
            trailing: mapChip(
              const Key('confirm-open-route'),
              Icons.map_outlined,
              s['openRoute'],
            ),
          ),
        if (widget.action == JobAction.arrive && job.customerName != null)
          clientRow(),
      ];
      children.add(card(facts));
    }

    // Buttons are pinned below the scrollable card (as on the estimate editor):
    // at 200% text / small heights the confirm action must stay reachable.
    final bottomButtons = <Widget>[
      _primaryButton(
        context,
        const Key('action-confirm'),
        confirmIcon,
        confirmLabel,
      ),
      if (widget.action == JobAction.accept) ...[
        const SizedBox(height: ZSpace.sm),
        OutlinedButton(
          key: const Key('confirm-decline-open'),
          onPressed: _busy
              ? null
              : () {
                  Navigator.pop(context);
                  widget.onDecline?.call();
                },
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
      ] else if (widget.action == JobAction.arrive) ...[
        const SizedBox(height: ZSpace.sm),
        _cancelButton(context, const Key('confirm-cancel'), s['stillEnRoute']),
      ] else if (widget.action == JobAction.depart) ...[
        const SizedBox(height: ZSpace.sm),
        _cancelButton(context, const Key('confirm-cancel'), s['cancelAction']),
      ],
    ];

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: children,
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: bottomButtons,
          ),
        ),
      ),
    );
  }
}

/// Ref 23: decline an assignment as a full screen - rose header icon and copy, a grey
/// order card, a required reason dropdown (taxonomy shared with the backend contract,
/// API 1.57.0) and an optional comment capped at 240 chars (the audit-event detail
/// column holds at most 300 chars; the mock's 0/500 counter is deliberately not copied).
/// Performs the decline itself and pops the server result back to the job screen,
/// exactly like [_ConfirmActionScreen].
class _DeclineScreen extends StatefulWidget {
  const _DeclineScreen({required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<_DeclineScreen> createState() => _DeclineScreenState();
}

class _DeclineScreenState extends State<_DeclineScreen> {
  static const _reasons = ['busy', 'far', 'specialty', 'personal', 'other'];
  String? _reason;
  final _comment = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _reason == null) return;
    setState(() => _busy = true);
    try {
      final comment = _comment.text.trim();
      final result = await widget.api.act(
        widget.job.id,
        JobAction.decline,
        declineReason: _reason,
        declineComment: comment.isEmpty ? null : comment,
      );
      if (!mounted) return;
      Navigator.pop(context, result);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      Navigator.pop(context, e);
    } catch (_) {
      if (!mounted) return;
      Navigator.pop(context, const JobsApiException(0, 'offline'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final job = widget.job;
    return Scaffold(
      appBar: AppBar(title: Text(s['declineScreenTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF3A1A20)
                      : const Color(0xFFFDE6E4),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.event_busy_outlined,
                  color: z.danger,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['declineTitle'],
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: z.ink,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s['declineBody'],
                      style: t.bodyMedium?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: z.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: z.outline.withValues(alpha: 0.55)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: ProPalette.tile(dark),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.build_outlined,
                        color: z.primary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.orderNumber == null
                                ? job.serviceTitle
                                : s['orderNumberTitle'].replaceAll(
                                    '{n}',
                                    job.orderNumber!,
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            job.serviceTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium?.copyWith(color: z.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ProStatusPill(
                      status: job.status,
                      label: statusLabel(s, job.status),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                _JobFact(
                  icon: Icons.location_on_outlined,
                  value: job.address,
                ),
                const SizedBox(height: ZSpace.xs),
                _JobFact(
                  icon: Icons.calendar_today_outlined,
                  value: formatSlotRange(s.lang, job.slot, job.slotEnd),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: s['declineReasonTitle'],
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text: ' *',
                  style: t.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: z.danger,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.xs),
          PopupMenuButton<String>(
            key: const Key('decline-reason-field'),
            initialValue: _reason,
            position: PopupMenuPosition.under,
            onSelected: (v) => setState(() => _reason = v),
            itemBuilder: (_) => [
              for (final code in _reasons)
                PopupMenuItem(
                  key: Key('decline-reason-$code'),
                  value: code,
                  child: Text(s['declineProReason_$code']),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: z.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: z.outline.withValues(alpha: 0.7)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _reason == null
                          ? s['declineReasonHint']
                          : s['declineProReason_$_reason'],
                      style: t.bodyLarge?.copyWith(
                        color: _reason == null ? z.muted : z.ink,
                      ),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down, color: z.muted, size: 26),
                ],
              ),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['problemComment'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          TextField(
            key: const Key('decline-comment'),
            controller: _comment,
            maxLines: 3,
            maxLength: 240,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: s['declineCommentHint'],
              counterText: '',
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_comment.text.length} / 240',
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('decline-confirm'),
                onPressed: _busy || _reason == null ? null : _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  backgroundColor: z.danger,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: t.labelLarge?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(_busy ? '…' : s['declineConfirmButton']),
              ),
              const SizedBox(height: ZSpace.sm),
              FilledButton(
                key: const Key('decline-back'),
                onPressed: _busy ? null : () => Navigator.pop(context),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: z.skeleton,
                  foregroundColor: z.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(s['cancelAction']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
