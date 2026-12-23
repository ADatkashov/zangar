import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

/// Ref 25: a red-tinted "order cancelled" banner followed by a tinted reason
/// block (the structured category only; the consumer free text never reaches Pro).
class JobCancellationCard extends StatelessWidget {
  const JobCancellationCard({super.key, required this.job});
  final Job job;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final tint = z.danger.withValues(alpha: 0.09);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.md),
      child: Column(
        children: [
          Container(
            key: const Key('job-cancelled-banner'),
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                Icon(Icons.cancel_outlined, color: z.danger, size: 44),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['cancelledTitle'],
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 22, fontWeight: FontWeight.w800, color: z.danger),
                      ),
                      Text(s['cancelledBody'], style: t.bodyMedium?.copyWith(color: z.ink)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (job.cancelReasonCategory != null) ...[
            const SizedBox(height: ZSpace.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(ZSpace.md),
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: z.danger),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['cancelCategoryTitle'], style: t.bodyMedium?.copyWith(color: z.danger)),
                        Text(
                          s['cancelCategory_${job.cancelReasonCategory}'],
                          key: const Key('job-cancel-category'),
                          style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600, color: z.ink),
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
    );
  }
}

/// Ref 25: the single exit of a cancelled order.
class JobBackToOrdersButton extends StatelessWidget {
  const JobBackToOrdersButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.md),
      child: OutlinedButton.icon(
        key: const Key('job-back-to-orders'),
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back),
        label: Text(Strings.of(context)['backToOrders']),
      ),
    );
  }
}
