import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';
import 'pro_palette.dart';

/// Status banner of the estimate card (refs 43/44/45): amber while waiting for the customer,
/// mint when approved, rose when rejected. Withdrawn estimates keep the plain card.
class JobEstimateBanner extends StatelessWidget {
  const JobEstimateBanner({super.key, required this.estimate});
  final Estimate estimate;

  @override
  Widget build(BuildContext context) {
    final e = estimate;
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
        dark ? ProPalette.tileDark : ProPalette.tileSoft,
        Icons.check_circle,
        z.primary,
        s['estApprovedTitle'],
        s['estApprovedBody'],
      ),
      EstimateStatus.rejected => (
        dark ? ProPalette.dangerTintDark : ProPalette.dangerTintLight,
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: dark ? 0.12 : 0.75),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: fg, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: zV31FontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(fontSize: 14.5, color: z.ink, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
