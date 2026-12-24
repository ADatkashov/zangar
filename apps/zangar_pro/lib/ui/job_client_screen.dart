import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_map_screen.dart';
import 'pro_chrome.dart';
import 'job_fact.dart';
import 'job_status.dart' show statusLabel;
import 'strings.dart';

/// Ref 34: about the customer as a dedicated screen. The avatar is the masked-name
/// initials (there is no customer photo API and no fake people); the call goes through
/// the platform session (B2), the map button opens the existing route screen.
/// «Написать» from the mock is absent: there is no consumer↔Pro chat contract.
class JobClientScreen extends StatefulWidget {
  const JobClientScreen({super.key, required this.api, required this.job});
  final JobsApi api;
  final Job job;

  @override
  State<JobClientScreen> createState() => _ClientScreenState();
}

class _ClientScreenState extends State<JobClientScreen> {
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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s['directionsFailed'])));
  }

  void _openMap() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JobMapScreen(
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
      appBar: proSubAppBar(context, s['clientTitle']),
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
                          ? Icon(Icons.person, color: z.primary, size: 34)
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
                    Icon(Icons.assignment_outlined, color: z.primary, size: 24),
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
                Divider(height: 17, color: z.outline.withValues(alpha: 0.55)),
                JobFact(icon: Icons.build_outlined, value: job.serviceTitle),
                Divider(height: 17, color: z.outline.withValues(alpha: 0.55)),
                JobFact(
                  icon: Icons.calendar_today_outlined,
                  value: formatSlotRange(s.lang, job.slot, job.slotEnd),
                ),
                if (job.note != null && job.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: ZSpace.sm),
                  Text(
                    s['clientComment'],
                    style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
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
