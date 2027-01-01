import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The phone root bar of the V3.1 Control frames: title and bell, no menu button (the menu is the «Ещё» tab).
/// With a [subtitle] it is the Today bar of 127:245682 (title over the date); without it the large section title of
/// 127:251964.
PreferredSizeWidget controlPhoneBar(BuildContext context, {required String title, String? subtitle, Widget? bell}) {
  final theme = zangarV31Theme(ZV31Family.work, Theme.of(context).brightness);
  final z = theme.extension<ZV31>()!;
  // AppBar caps the scale of its title the same way.
  final scale = math.min(MediaQuery.textScalerOf(context).scale(16) / 16, 1.34);
  final height = math.max(kToolbarHeight, subtitle == null ? 36 * scale + 8 : 44 * scale + 20);
  return AppBar(
    automaticallyImplyLeading: false,
    toolbarHeight: height,
    titleSpacing: 20,
    backgroundColor: theme.scaffoldBackgroundColor,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    title: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A long name shrinks instead of losing its end.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            title,
            key: const Key('shell-title'),
            style: (subtitle == null ? ZV31Text.headline : ZV31Text.title).copyWith(color: z.ink),
          ),
        ),
        if (subtitle != null)
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    ),
    actions: [?bell, const SizedBox(width: 8)],
  );
}
