import 'package:zangar_beauty_api/zangar_beauty_api.dart';

/// What the client has chosen on a salon page.
class BookingDraft {
  const BookingDraft({this.services = const [], this.master, this.slot});
  final List<SalonOffer> services;

  /// Null: any free specialist.
  final SalonMaster? master;
  final BeautySlot? slot;

  static const maxServices = 10;

  List<String> get ids => [for (final s in services) s.id];
  int get minutes => services.fold(0, (n, s) => n + s.minutes);
  int get price => services.fold(0, (n, s) => n + s.price);
  bool get priceFrom => services.any((s) => s.priceFrom);
  bool get complete => services.isNotEmpty && slot != null;

  bool has(SalonOffer o) => services.any((s) => s.id == o.id);

  /// Changing the visit or the specialist invalidates the chosen time.
  BookingDraft toggle(SalonOffer o) => BookingDraft(
        services: has(o) ? [for (final s in services) if (s.id != o.id) s] : [...services, o],
        master: master,
      );

  BookingDraft withMaster(SalonMaster? m) => BookingDraft(services: services, master: m);

  BookingDraft withSlot(BeautySlot? s) => BookingDraft(services: services, master: master, slot: s);
}
