import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'report_order_header.dart';
import 'report_photos.dart';

/// Ref 54: completion confirmation as a full screen - order card with the
/// «К завершению» stage pill, a work summary (service + approved total; the
/// mock's execution-duration row has no timestamps in the contract and is
/// omitted), the result photo groups and an amber warning. Performs the
/// complete action itself and pops the server result back, like
/// the action confirmation screen.
class JobCompletionScreen extends StatefulWidget {
  const JobCompletionScreen({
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
  State<JobCompletionScreen> createState() => _CompleteConfirmScreenState();
}

class _CompleteConfirmScreenState extends State<JobCompletionScreen> {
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
    if (_busy) {
      return; // one request at a time: a double tap must not send twice
    }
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

    Widget summaryRow(IconData icon, String text, {String? boldValue}) {
      final style = TextStyle(fontSize: 14.5, color: z.ink, height: 1.3);
      return Column(
        children: [
          Divider(height: 16, color: z.outline.withValues(alpha: 0.6)),
          Row(
            children: [
              Icon(icon, color: z.primary, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: style,
                    children: [
                      TextSpan(text: text),
                      if (boldValue != null)
                        TextSpan(
                          text: boldValue,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Scaffold(
      appBar: proSubAppBar(context, s['completeScreenTitle']),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        children: [
          ZCard(
            padding: const EdgeInsets.all(12),
            child: ReportOrderHeader(
              tile: tile(Icons.assignment_turned_in_outlined),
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
              pill: Container(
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
            ),
          ),
          const SizedBox(height: 10),
          ZCard(
            padding: const EdgeInsets.all(12),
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
                    '${s['finalTotalLabel']}: ',
                    boldValue: ProKit.money(approvedTotal),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ZCard(
            padding: const EdgeInsets.all(12),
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
                    reportPhotoGroup(
                      context,
                      s,
                      s['photosBefore'],
                      beforeCount,
                      _beforeUrl,
                      captionOnPhoto: true,
                    ),
                    const SizedBox(width: ZSpace.sm),
                    reportPhotoGroup(
                      context,
                      s,
                      s['photosAfter'],
                      afterCount,
                      _afterUrl,
                      captionOnPhoto: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const _CompleteWarning(),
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
                  minimumSize: const Size.fromHeight(50),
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
                  minimumSize: const Size.fromHeight(48),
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

/// Amber «are you sure» notice of ref 54.
class _CompleteWarning extends StatelessWidget {
  const _CompleteWarning();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('complete-warning'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF3A2E12) : const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline,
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
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: z.ink,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s['confirmCompleteBody'],
                  style: t.bodySmall?.copyWith(color: z.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
