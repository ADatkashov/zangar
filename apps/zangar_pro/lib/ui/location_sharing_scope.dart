import 'package:material_ui/material_ui.dart';

import '../location/location_sharing.dart';

/// Offers the app's sharing controller to the screens and rebuilds them when its state changes.
class LocationSharingScope extends InheritedNotifier<LocationSharing> {
  const LocationSharingScope({super.key, required LocationSharing? sharing, required super.child})
    : super(notifier: sharing);

  static LocationSharing? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LocationSharingScope>()?.notifier;

  /// For event handlers: no rebuild dependency.
  static LocationSharing? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LocationSharingScope>()?.notifier;
}
