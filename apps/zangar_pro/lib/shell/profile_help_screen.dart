import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../ui/disputes_screen.dart';
import '../ui/pro_v31.dart';
import '../ui/strings.dart';
import '../ui/support_screen.dart';
import 'profile_green_scaffold.dart';
import 'profile_widgets.dart';

/// Help page (ref 76): FAQ and the way to write to support.
class ProfileHelpScreen extends StatelessWidget {
  const ProfileHelpScreen({super.key, required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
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
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: ZSpace.sm),
            child: Semantics(
              header: true,
              child: Text(s['helpFaqTitle'], style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ),
          ),
          for (final n in [1, 5, 2, 3, 6, 7, 4])
            ExpansionTile(
              key: Key('faq-$n'),
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: Icon(faqIcons[n], color: z.ink, size: 20),
              title: Text(s['faq${n}Q'], style: ZV31Text.body.copyWith(color: z.ink)),
              children: [ListTile(title: Text(s['faq${n}A']))],
            ),
          ProfileMenuRow(
            key: const Key('help-disputes'),
            icon: Icons.gavel_outlined,
            label: s['disputesTitle'],
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DisputesScreen(api: api))),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, ZSpace.md, 20, 0),
            child: ProNotice(s['supportBody'], key: const Key('support-body')),
          ),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(20, ZSpace.sm, 20, 12),
        child: FilledButton(
          key: const Key('help-write-support'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => SupportScreen(api: api)),
          ),
          child: Text(s['writeToSupport'], textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
