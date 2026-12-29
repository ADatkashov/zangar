import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_brand.dart';

/// Sub-screen header of the references: the brand lockup row on top, then back arrow + 22 px title
/// (and an optional muted subtitle) - the same composition the job-details screen draws.
AppBar proSubAppBar(BuildContext context, String title, {String? subtitle, Key? backKey}) {
  final z = ZangarColors.of(context);
  return AppBar(
    toolbarHeight: subtitle == null ? 108 : 128,
    automaticallyImplyLeading: false,
    titleSpacing: 0,
    title: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(padding: EdgeInsets.only(left: 16), child: ProBrandRow()),
        const SizedBox(height: 6),
        Row(
          children: [
            BackButton(
              key: backKey,
              style: const ButtonStyle(iconSize: WidgetStatePropertyAll(28)),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Manrope', fontSize: 22, fontWeight: FontWeight.w700, color: z.ink, height: 1.25),
              ),
            ),
          ],
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(left: 52, right: 16),
            child: Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: z.muted),
            ),
          ),
      ],
    ),
  );
}
