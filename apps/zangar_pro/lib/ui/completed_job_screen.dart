import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_payment_card.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'job_done_medallion.dart';

class CompletedJobScreen extends StatefulWidget {
  const CompletedJobScreen({
    super.key,
    required this.job,
    required this.estimates,
    required this.api,
  });
  final Job job;
  final List<Estimate> estimates;
  final JobsApi api;

  @override
  State<CompletedJobScreen> createState() => _CompletedJobScreenState();
}

class _CompletedJobScreenState extends State<CompletedJobScreen> {
  /// The server's final amount replaces the locally summed estimates once known.
  int? _serverTotal;

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final estimates = widget.estimates;
    final approved = estimates.where((e) => e.status == EstimateStatus.approved);
    final total = _serverTotal ?? (approved.isEmpty ? null : approved.fold<int>(0, (a, e) => a + e.amountTenge));
    final s = Strings.of(context);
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.lg),
            child: Text(
              s['jobDoneTitle'],
              key: const Key('job-done-title'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: z.ink,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
            child: Text(
              s['jobDoneBody'],
              textAlign: TextAlign.center,
              style: t.bodyLarge?.copyWith(color: z.ink, height: 1.35),
            ),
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
                          // The pill drops under the title when narrow.
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                            spacing: ZSpace.sm,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.orderNumber == null
                            ? job.serviceTitle
                            : s['orderNumberTitle'].replaceAll(
                                '{n}',
                                job.orderNumber!,
                              ),
                        style: t.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (job.orderNumber != null)
                        Text(
                          job.serviceTitle,
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                    ],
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
                          ),
                          const SizedBox(height: ZSpace.sm),
                          _DoneFact(Icons.location_on_outlined, job.address),
                          _DoneFact(
                            Icons.calendar_today_outlined,
                            formatWhen(s.lang, job.slot),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (total != null) ...[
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
                        ProKit.money(total),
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
              side: BorderSide(color: z.primary, width: 1.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: t.labelLarge?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          // Below the two actions of ref 55, which keeps its composition; right after completion
          // the client has not confirmed yet, so nothing here needs the specialist.
          const SizedBox(height: ZSpace.md),
          JobPaymentCard(
            api: widget.api,
            job: job,
            onLoaded: (p) => setState(() => _serverTotal = p.amountTenge),
          ),
        ],
      ),
    );
  }
}

/// A plain icon line of the completed order card (ref 55).
class _DoneFact extends StatelessWidget {
  const _DoneFact(this.icon, this.value);
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: z.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
