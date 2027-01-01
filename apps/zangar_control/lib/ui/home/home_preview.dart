import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../home/home_models.dart';
import '../localization/loc.dart';
import 'block_card.dart' show blockName;

/// The side panel of the layout editor (Figma 127:246882). The frame pictures the client app with photos; Control has
/// no images or cards of it, so the panel says so and lists the enabled blocks of the draft in their order.
class HomePreview extends StatelessWidget {
  const HomePreview({super.key, required this.blocks});
  final List<HomeBlock> blocks;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final shown = [for (final b in blocks) if (b.enabled) b];
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        key: const Key('home-preview'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: z.surface,
          borderRadius: BorderRadius.circular(z.radiusCard),
          border: Border.all(color: z.divider),
        ),
        child: ListView(
          children: [
            Text(l['hmPreviewTitle'], style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            const SizedBox(height: 4),
            Text(l['hmPreviewNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            const SizedBox(height: 12),
            if (shown.isEmpty) Text(l['hmPreviewEmpty'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
            for (final b in shown)
              ZV31SummaryLine(label: blockName(l, b.key), value: '${b.limit}'),
          ],
        ),
      ),
    );
  }
}
