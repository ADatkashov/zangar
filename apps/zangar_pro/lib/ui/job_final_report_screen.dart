import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'job_status.dart' show statusLabel;
import 'pro_kit.dart';
import 'strings.dart';
import 'report_order_header.dart';
import 'report_photos.dart';
import 'job_completion_screen.dart';

/// Ref 53: the final report as a full screen - order facts, the approved
/// estimate's works/materials checklist, before/after photo groups and the
/// approved total. The mock's master-comment card has no contract field (the
/// completion action carries no comment) and is omitted, not filled with the
/// customer's booking note. Continues to the completion confirmation (ref 54),
/// whose result (server job or error) is popped straight back to the job screen.
class JobFinalReportScreen extends StatefulWidget {
  const JobFinalReportScreen({
    super.key,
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
  State<JobFinalReportScreen> createState() => _FinalReportScreenState();
}

class _FinalReportScreenState extends State<JobFinalReportScreen> {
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
        builder: (_) => JobCompletionScreen(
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
    final approvedTotal = approved.fold<int>(0, (a, e) => a + e.amountTenge);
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
          (p) => p.kind == PhotoKind.before && p.status == PhotoStatus.uploaded,
        )
        .length;
    final afterCount = widget.photos
        .where(
          (p) => p.kind == PhotoKind.after && p.status == PhotoStatus.uploaded,
        )
        .length;
    final orderTitle = job.orderNumber == null
        ? job.serviceTitle
        : s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!);

    Widget factRow(IconData icon, String value) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: z.muted, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(value, style: t.bodySmall)),
          ],
        ),
      );
    }

    final children = <Widget>[
      ZCard(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportOrderHeader(
              tile: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ProPalette.tile(dark),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.build_outlined, color: z.primary, size: 26),
              ),
              title: Column(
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
              // The pill shows the real server status; the mock's «Выполнен»
              // would claim a completion the server has not recorded yet.
              pill: ProStatusPill(
                status: job.status,
                label: statusLabel(s, job.status),
              ),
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
      children.add(const SizedBox(height: 8));
      children.add(
        ZCard(
        padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(
                context,
                Icons.check_circle,
                s['doneWorksTitle'],
                z,
              ),
              const SizedBox(height: 6),
              for (final l in serviceLines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(Icons.check_box, color: z.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(l.title, style: t.bodySmall)),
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

    children.add(const SizedBox(height: 8));
    children.add(
      ZCard(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              context,
              Icons.photo_library_outlined,
              s['photosListTitle'],
              z,
            ),
            const SizedBox(height: ZSpace.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                reportPhotoGroup(
                  context,
                  s,
                  s['photosBeforeWork'],
                  beforeCount,
                  _beforeUrl,
                  height: 92,
                ),
                const SizedBox(width: ZSpace.sm),
                reportPhotoGroup(
                  context,
                  s,
                  s['photosAfterWork'],
                  afterCount,
                  _afterUrl,
                  height: 92,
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

    final totalBand = approvedTotal == 0
        ? null
        : Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
          );

    if (materialLines.isNotEmpty) {
      children.add(const SizedBox(height: 8));
      children.add(
        ZCard(
        padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(
                context,
                Icons.layers_outlined,
                s['doneMaterialsTitle'],
                z,
              ),
              const SizedBox(height: 6),
              for (final l in materialLines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text(l.title, style: t.bodySmall)),
                      SizedBox(
                        width: 48,
                        child: Text(
                          '${l.qty} ${l.unit}',
                          textAlign: TextAlign.end,
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      ),
                      SizedBox(
                        width: 76,
                        child: Text(
                          ProKit.money(l.totalTenge),
                          textAlign: TextAlign.end,
                          style: t.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ?totalBand,
            ],
          ),
        ),
      );
    } else if (totalBand != null) {
      children.addAll([const SizedBox(height: 8), totalBand]);
    }

    return Scaffold(
      appBar: proSubAppBar(context, s['finalReportTitle']),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
