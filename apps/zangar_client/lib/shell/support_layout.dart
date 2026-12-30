import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'support_center.dart';

String supportCategoryLabel(Strings s, SupportCategory c) => switch (c) {
  SupportCategory.order => s['supportCatOrder'],
  SupportCategory.payment => s['supportCatPayment'],
  SupportCategory.app => s['supportCatApp'],
  SupportCategory.other => s['supportCatOther'],
};

IconData supportCategoryIcon(SupportCategory c) => switch (c) {
  SupportCategory.order => Icons.build_outlined,
  SupportCategory.payment => Icons.credit_card_outlined,
  SupportCategory.app => Icons.phone_android_outlined,
  SupportCategory.other => Icons.chat_bubble_outline_rounded,
};

/// Centered title header (refs 41/42/43): back at left, balanced spacer at right. The title wraps rather than
/// truncating, so it stays readable with large system text.
Widget supportHeader(BuildContext context, String title) {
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
            key: const Key('support-title'),
            textAlign: TextAlign.center,
            style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink, height: 1.15),
          ),
        ),
        SizedBox(width: u(96)),
      ],
    ),
  );
}

Widget supportScale(BuildContext context, Widget Function(BuildContext context) body) {
  return LayoutBuilder(
    builder: (context, box) {
      return ZHomeScale(
        unit: ZHomeScale.unitFor(box.maxWidth),
        child: Builder(builder: body),
      );
    },
  );
}
