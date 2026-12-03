import 'package:flutter/widgets.dart';

import 'repository.dart';

/// Gives the screens the booking backend and a clock (tests inject fakes; the real app injects [NotConnectedBackend]
/// until the contract exists).
class BookingScope extends InheritedWidget {
  const BookingScope({super.key, required this.catalog, required this.api, required this.now, required super.child});

  final ServiceCatalog catalog;
  final BookingApi api;
  final DateTime Function() now;

  static BookingScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<BookingScope>()!;

  @override
  bool updateShouldNotify(BookingScope old) => catalog != old.catalog || api != old.api;
}
