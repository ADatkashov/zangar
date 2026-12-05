import 'models.dart';

/// Service catalog and slot availability (read-only for the consumer).
abstract interface class ServiceCatalog {
  Future<List<ServiceOffer>> listServices();
  Future<List<TimeSlot>> slots(String serviceId, DateTime day);
}

/// Booking requests. Confirmation is done by the partner (ZANGAR Business); the consumer app only reads the status.
abstract interface class BookingApi {
  Future<BookingRequest> submit(BookingDraft draft);
  Future<BookingRequest> refresh(String id);
  Future<List<BookingRequest>> mine();
  Future<List<PriceProposal>> prices(String id);
  Future<PriceProposal> decidePrice(String id, String priceId, {required bool approve});
}

/// Wired into the real app until the backend contract exists: every call reports the missing contract honestly
/// (the UI shows the "service not connected" state), and no sample data is invented.
class NotConnectedBackend implements ServiceCatalog, BookingApi {
  const NotConnectedBackend();
  static const _e = ContractUnavailable('no booking API in this environment');

  @override
  Future<List<ServiceOffer>> listServices() async => throw _e;
  @override
  Future<List<TimeSlot>> slots(String serviceId, DateTime day) async => throw _e;
  @override
  Future<BookingRequest> submit(BookingDraft draft) async => throw _e;
  @override
  Future<BookingRequest> refresh(String id) async => throw _e;
  @override
  Future<List<BookingRequest>> mine() async => throw _e;
  @override
  Future<List<PriceProposal>> prices(String id) async => throw _e;
  @override
  Future<PriceProposal> decidePrice(String id, String priceId, {required bool approve}) async => throw _e;
}
