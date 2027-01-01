import 'package:flutter/widgets.dart';

import '../booking/repository.dart';
import 'address_map.dart';
import 'checkout_api.dart';
import 'location.dart';
import 'photo_io.dart';

/// The platform side of the checkout (camera/gallery, upload, location, map). The real app injects the system implementations;
/// tests inject fakes of the platform only, never of the data.
class CheckoutScope extends InheritedWidget {
  const CheckoutScope({
    super.key,
    this.api = const NotConnectedBackend(),
    required this.picker,
    required this.uploader,
    required this.location,
    this.mapBuilder = kundeAddressMap,
    required super.child,
  });

  final CheckoutApi api;
  final PhotoPicker picker;
  final PhotoUploader uploader;
  final LocationSource location;
  final AddressMapBuilder mapBuilder;

  static CheckoutScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<CheckoutScope>()!;

  @override
  bool updateShouldNotify(CheckoutScope old) => api != old.api || picker != old.picker || uploader != old.uploader || location != old.location || mapBuilder != old.mapBuilder;
}

/// "На главную" from the order-placed screen: the bottom bar listens and switches to the Home tab.
class HomeNavigation {
  HomeNavigation._();
  static final ValueNotifier<int> goHome = ValueNotifier<int>(0);
  static void requestHome() => goHome.value++;

  /// A category the shell should open in the catalog (a deep link); the shell takes it and clears it.
  static final ValueNotifier<String?> openCatalog = ValueNotifier<String?>(null);

  /// A bottom tab tapped on a screen above the shell; the shell takes it and clears it.
  static final ValueNotifier<int?> openTab = ValueNotifier<int?>(null);
}
