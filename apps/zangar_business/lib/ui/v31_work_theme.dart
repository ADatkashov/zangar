import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_chrome.dart';

/// The shared V3.1 work theme for this app. [ZangarColors] stays available, mapped to the same V3.1 colours,
/// for the shared widgets that still read it.
ThemeData businessTheme(Brightness brightness) {
  final base = zangarV31Theme(ZV31Family.work, brightness);
  final v = base.extension<ZV31>()!;
  final shared = ZangarColors(
    background: v.bg,
    card: v.surface,
    ink: v.ink,
    muted: v.inkMuted,
    outline: v.divider,
    skeleton: v.surfaceAlt,
    primary: v.primary,
    onPrimary: v.onPrimary,
    primaryContainer: v.primarySoft,
    onPrimaryContainer: v.onPrimarySoft,
    danger: v.dangerFg,
    onDanger: v.surface,
    pending: ZStatusColors(fg: v.warningFg, bg: v.warningBg),
    confirmed: ZStatusColors(fg: v.onPrimarySoft, bg: v.primarySoft),
    success: ZStatusColors(fg: v.successFg, bg: v.successBg),
    neutral: ZStatusColors(fg: v.inkMuted, bg: v.surfaceAlt),
  );
  return base.copyWith(extensions: [v, shared], navigationBarTheme: bizNavigationBarTheme(shared));
}

/// Keeps a ported screen on the V3.1 work theme even under a host that sets another one.
class V31WorkTheme extends StatelessWidget {
  const V31WorkTheme({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final outer = Theme.of(context);
    return Theme(data: businessTheme(outer.brightness).copyWith(platform: outer.platform), child: child);
  }
}
