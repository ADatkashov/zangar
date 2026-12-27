import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:material_ui/material_ui.dart';

/// Central system/gesture Back policy of the Control shell: open drawer, then the section's pushed screens (honouring
/// unsaved-changes guards via `maybePop`), then any other section returns to Home; only Home leaves the app (Android).
/// Dialogs and sheets sit above the shell route and are dismissed by the framework before this runs.
Future<void> handleSectionBack({
  required bool didPop,
  required ScaffoldState? scaffold,
  required NavigatorState? nested,
  required bool atHome,
  required VoidCallback goHome,
}) async {
  if (didPop) return;
  if (scaffold != null && scaffold.isDrawerOpen) {
    scaffold.closeDrawer();
    return;
  }
  if (nested != null && await nested.maybePop()) return;
  if (!atHome) {
    goHome();
    return;
  }
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    await SystemNavigator.pop();
  }
}
