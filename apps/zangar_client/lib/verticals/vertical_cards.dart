import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'verticals_api.dart';
import 'verticals_controller.dart';

/// The direction cards of Home and Services (Design V2): two columns, so further directions continue below without a redesign.
class VerticalCards extends StatelessWidget {
  const VerticalCards({super.key, required this.controller, required this.onOpen});

  final VerticalsController controller;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        // Not told by the server: the direction every build has, with the app's own wording.
        final items = controller.items ?? [Vertical(code: Vertical.homeServices, title: s['verticalHome'], subtitle: s['verticalHomeBody'])];
        if (items.isEmpty) {
          return Text(s['verticalsNone'], key: const Key('verticals-none'), style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted));
        }
        return LayoutBuilder(
          builder: (context, box) {
            final width = items.length == 1 ? box.maxWidth : (box.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final v in items) SizedBox(width: width, child: _VerticalCard(vertical: v, onTap: () => onOpen(v.code)))],
            );
          },
        );
      },
    );
  }
}

class _VerticalCard extends StatelessWidget {
  const _VerticalCard({required this.vertical, required this.onTap});

  final Vertical vertical;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final beauty = vertical.code == 'beauty';
    final radius = BorderRadius.circular(z.radiusCard);
    return Semantics(
      button: true,
      child: Material(
        color: beauty ? z.surfaceAlt : z.primarySoft,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('vertical-${vertical.code}'),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 136),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(vertical.title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                  Text(vertical.subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  Align(alignment: Alignment.bottomRight, child: Icon(beauty ? Icons.content_cut_rounded : Icons.handyman_rounded, size: 48, color: z.primary)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
