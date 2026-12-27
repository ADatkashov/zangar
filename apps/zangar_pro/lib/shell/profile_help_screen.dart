import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/pro_chrome.dart';
import '../ui/strings.dart';
import '../ui/support_screen.dart';
import 'profile_green_scaffold.dart';

/// Help page (ref 76): FAQ and the way to write to support.
class ProfileHelpScreen extends StatelessWidget {
  const ProfileHelpScreen({super.key, required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Ref 76 order: orders, payment, estimate, photos, schedule, profile,
    // availability. Icons mirror the mock's per-question glyphs.
    const faqIcons = {
      1: Icons.call_outlined,
      5: Icons.payments_outlined,
      2: Icons.receipt_long_outlined,
      3: Icons.photo_camera_outlined,
      6: Icons.calendar_month_outlined,
      7: Icons.person_outline,
      4: Icons.schedule_outlined,
    };
    return ProfileGreenScaffold(
      title: s['helpTitle'],
      light: true,
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ProPalette.tile(dark),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          s['helpHeroTitle'],
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: z.ink,
                            height: 1.25,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(s['helpHeroBody'], style: t.bodyMedium),
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Icon(Icons.headset_mic, color: z.primary, size: 56),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Semantics(
            header: true,
            child: Text(
              s['helpFaqTitle'],
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: z.ink,
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          ZCard(
            child: Column(
              children: [
                for (final n in [1, 5, 2, 3, 6, 7, 4]) ...[
                  // Ref 76: hairline between questions, compact rows.
                  if (n != 1) Divider(height: 1, color: z.outline),
                  ExpansionTile(
                    key: Key('faq-$n'),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    visualDensity: VisualDensity.compact,
                    leading: Icon(faqIcons[n], color: z.primary, size: 24),
                    title: Text(s['faq${n}Q']),
                    children: [ListTile(title: Text(s['faq${n}A']))],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton(
            key: const Key('help-write-support'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => SupportScreen(api: api)),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.chat_bubble_outline, size: 24),
                const SizedBox(width: ZSpace.sm),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s['writeToSupport'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelLarge?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: onPrimary,
                        ),
                      ),
                      Text(
                        s['supportReplyNote'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(
                          color: onPrimary.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['supportBody'], key: const Key('support-body')),
        ],
      ),
    );
  }
}
