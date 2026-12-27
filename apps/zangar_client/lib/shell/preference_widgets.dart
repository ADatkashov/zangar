import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Centered title header (refs 33/34): back at left, balanced spacer at right.
Widget settingsHeader(BuildContext context, String title) {
  final u = context.hpx;
  final c = ZHomeColors.of(context);
  return Padding(
    padding: EdgeInsets.fromLTRB(u(14), u(14), u(14), u(8)),
    child: Row(
      children: [
        Semantics(
          button: true,
          label: Strings.of(context)['detailsBack'],
          child: InkWell(
            key: const Key('checkout-back'),
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).maybePop(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: SizedBox(
                width: u(96),
                height: u(96),
                child: Icon(Icons.arrow_back_rounded, size: u(54), color: c.accent),
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: zHomeText(
              size: u(38),
              weight: FontWeight.w800,
              color: c.ink,
              height: 1.15,
            ),
          ),
        ),
        SizedBox(width: u(96)),
      ],
    ),
  );
}

/// Radio ring of the language/theme option cards (refs 35/37): violet ring + dot when
/// selected, empty ring otherwise. Selection is local until «Сохранить».
Widget preferenceRadioRing(BuildContext context, bool selected) {
  final u = context.hpx;
  final c = ZHomeColors.of(context);
  return Container(
    width: u(52),
    height: u(52),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: selected ? c.accent : c.dotIdle, width: 2.5),
    ),
    child: selected
        ? Center(
            child: Container(
              width: u(26),
              height: u(26),
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
              ),
            ),
          )
        : null,
  );
}
