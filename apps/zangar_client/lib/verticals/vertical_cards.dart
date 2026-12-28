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
    final u = context.hpx;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        // Not told by the server: the direction every build has, with the app's own wording.
        final items = controller.items ?? [Vertical(code: Vertical.homeServices, title: s['verticalHome'], subtitle: s['verticalHomeBody'])];
        if (items.isEmpty) {
          return Text(s['verticalsNone'], key: const Key('verticals-none'), style: zHomeText(size: u(28), color: ZHomeColors.of(context).hint));
        }
        return LayoutBuilder(
          builder: (context, box) {
            final width = items.length == 1 ? box.maxWidth : (box.maxWidth - u(20)) / 2;
            return Wrap(
              spacing: u(20),
              runSpacing: u(20),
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
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final beauty = vertical.code == 'beauty';
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = dark
        ? (beauty ? const [Color(0xFF3A2436), Color(0xFF2C1C2D)] : const [Color(0xFF322947), Color(0xFF272038)])
        : (beauty ? const [Color(0xFFF9EDF3), Color(0xFFF4DFE8)] : const [Color(0xFFEEE9FD), Color(0xFFDAD2FA)]);
    return Semantics(
      button: true,
      child: Material(
        color: c.card,
        borderRadius: BorderRadius.circular(u(40)),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)),
          child: InkWell(
            key: Key('vertical-${vertical.code}'),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: u(300)),
              child: Padding(
                padding: EdgeInsets.all(u(28)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(vertical.title, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                    SizedBox(height: u(8)),
                    Text(vertical.subtitle, style: zHomeText(size: u(24), color: c.hint, height: 1.3)),
                    SizedBox(height: u(24)),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Icon(beauty ? Icons.content_cut_rounded : Icons.handyman_rounded, size: u(110), color: c.accent),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
