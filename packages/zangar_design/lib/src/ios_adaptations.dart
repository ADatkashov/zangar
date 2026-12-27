import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

/// App-wide iOS behaviour, placed in `MaterialApp.builder`. Android gets [child] unchanged.
///
/// - Tapping empty space closes the keyboard: iOS has no Back button and its number pad has no «Done» key.
/// - Status-bar text follows the app theme on screens without an app bar (the chosen theme may differ from the
///   system one). Deeper regions ([AppBar], [ZIosStatusBarOnDark]) still win.
class ZIosAdaptations extends StatelessWidget {
  const ZIosAdaptations({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return child;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(statusBarBrightness: Theme.of(context).brightness),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child,
      ),
    );
  }
}

/// Light iOS status-bar text for a header with a dark or saturated background and no [AppBar].
/// Sets only the iOS field, so Android is unaffected.
class ZIosStatusBarOnDark extends StatelessWidget {
  const ZIosStatusBarOnDark({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: const SystemUiOverlayStyle(statusBarBrightness: Brightness.dark),
    child: child,
  );
}
