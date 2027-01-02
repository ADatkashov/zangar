import 'package:zangar_design/zangar_design.dart' show CityTime;

import 'appointment.dart';
import 'core.dart';
import 'reports.dart';
import 'salon.dart';

/// The salon side of the Beauty service (`/api/v1/partner/*` and the catalog reads it needs).
class BeautyApi {
  BeautyApi({required String baseUrl, required BeautySend send, Duration timeout = const Duration(seconds: 100)})
      : _t = BeautyTransport(baseUrl: baseUrl, send: send, timeout: timeout);

  final BeautyTransport _t;

  /// For the parts of the salon API kept in their own files.
  BeautyTransport get transport => _t;

  // Salon.
  Future<Salon> salon() async => Salon.fromJson(await _t.object('GET', '/partner/me'));

  Future<Salon> saveSalon({required String name, String? address, num? latitude, num? longitude}) async => Salon.fromJson(
      await _t.object('PUT', '/partner/me', body: {'name': name, 'addressText': address, 'latitude': latitude, 'longitude': longitude}));

  Future<List<WorkingDay>> schedule() => _t.list('/partner/schedule', WorkingDay.fromJson);

  Future<void> saveSchedule(List<WorkingDay> days) =>
      _t.call('PUT', '/partner/schedule', body: {'days': [for (final d in days) d.toJson()]});

  Future<List<SalonReview>> reviews({required bool published}) =>
      _t.list('/partner/reviews', SalonReview.fromJson, query: {'published': published});

  // Appointments.
  Future<List<Appointment>> appointments() => _t.list('/partner/appointments', Appointment.fromJson);

  /// Rows a list endpoint without paging returns at most: it keeps the oldest ones.
  static const listCap = 200;
  static const _pageGuard = 50;

  /// Appointments of the salon between [from] and [to] (city dates), page after page. A server without ranges or pages
  /// ignores the parameters and repeats its one list; the answer is then marked truncated when that list is full.
  Future<AppointmentList> appointmentList({DateTime? from, DateTime? to}) async {
    final items = <String, Appointment>{};
    for (var page = 0; page < _pageGuard; page++) {
      final rows = await _t.list('/partner/appointments', Appointment.fromJson, query: {
        'from': from == null ? null : _date(from),
        'to': to == null ? null : _date(to),
        'page': page,
        'size': listCap,
      });
      final before = items.length;
      for (final a in rows) {
        items[a.id] = a;
      }
      if (rows.length < listCap) return AppointmentList([...items.values]);
      if (items.length == before) break;
    }
    return AppointmentList([...items.values], truncated: true);
  }

  static String _date(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

  Future<Appointment> appointment(String id) async => Appointment.fromJson(await _t.object('GET', '/partner/appointments/$id'));

  /// A lifecycle action without a body: decline, cancel, start, complete or no-show.
  Future<Appointment> act(Appointment a, String action) async => Appointment.fromJson(await _t.object(
      'POST', '/partner/appointments/${a.id}/$action', query: {'expectedVersion': a.version}));

  Future<Appointment> confirm(Appointment a, {String? specialistId}) async => Appointment.fromJson(await _t.object(
      'POST', '/partner/appointments/${a.id}/confirm',
      body: specialistId == null ? null : {'specialistId': specialistId}, query: {'expectedVersion': a.version}));

  Future<Appointment> assign(Appointment a, String specialistId) async => Appointment.fromJson(await _t.object(
      'POST', '/partner/appointments/${a.id}/assign',
      body: {'specialistId': specialistId}, query: {'expectedVersion': a.version}));

  Future<Appointment> reschedule(Appointment a, DateTime slot, {String? specialistId}) async => Appointment.fromJson(await _t.object(
      'POST', '/partner/appointments/${a.id}/reschedule',
      body: {'slotStart': CityTime.toWire(slot), 'specialistId': specialistId}, query: {'expectedVersion': a.version}));

  /// Free starts of a visit of [serviceIds] on [date].
  Future<List<DateTime>> slotsFor(List<String> serviceIds, DateTime date, {String? specialistId}) async =>
      _free(await _t.list('/catalog/services/${serviceIds.first}/slots', (j) => j, query: {
        'date': _date(date),
        'specialistId': specialistId,
        'serviceIds': serviceIds.length > 1 ? serviceIds : null,
      }));

  static List<DateTime> _free(List<Map<String, dynamic>> slots) =>
      [for (final slot in slots) if (slot['available'] == true) CityTime.parse(slot['start'] as String)];

  /// Starts a visit can move to. The salon's own read ignores the visit's current time; an older server
  /// lacks it, so the public slots answer instead.
  Future<List<DateTime>> freeSlots(Appointment a, DateTime date, {String? specialistId}) async {
    try {
      return _free(await _t.list('/partner/appointments/${a.id}/reschedule-slots', (j) => j,
          query: {'date': _date(date), 'specialistId': specialistId}));
    } on BeautyException catch (e) {
      if (e.code != 'not_found') rethrow;
      final ids = [for (final item in a.items) item.serviceId];
      return slotsFor(ids.isEmpty ? [a.serviceId] : ids, date, specialistId: specialistId);
    }
  }

  /// A visit the salon enters itself (walk-in or phone). [key] makes a retry create nothing twice.
  Future<Appointment> createVisit({
    required String key,
    required List<String> serviceIds,
    required DateTime slot,
    required String clientName,
    String? clientPhone,
    String? specialistId,
  }) async =>
      Appointment.fromJson(await _t.object('POST', '/partner/appointments', headers: {'Idempotency-Key': key}, body: {
        'serviceIds': serviceIds,
        'specialistId': specialistId,
        'slotStart': CityTime.toWire(slot),
        'clientName': clientName,
        'clientPhone': clientPhone,
      }));

  /// The period totals of the server; null when this server has no reports.
  Future<FinanceReport?> financeReport(DateTime from, DateTime to) async {
    try {
      return FinanceReport.fromJson(
          await _t.object('GET', '/partner/reports/finance', query: {'from': _date(from), 'to': _date(to)}));
    } on BeautyException catch (e) {
      if (e.code != 'not_found') rethrow;
      return null;
    }
  }

  Future<Payment> payment(String appointmentId) async =>
      Payment.fromJson(await _t.object('GET', '/partner/appointments/$appointmentId/payment'));

  Future<Payment> confirmPayment(String appointmentId, int amountTenge) async => Payment.fromJson(await _t.object(
      'POST', '/partner/appointments/$appointmentId/payment/confirm', body: {'amountTenge': amountTenge}));

  Future<Payment> rejectPayment(String appointmentId, String reason) async => Payment.fromJson(
      await _t.object('POST', '/partner/appointments/$appointmentId/payment/reject', body: {'reason': reason}));

  /// Names the final amount of a "from" price; it is due only once the client accepts it.
  Future<Payment> proposeFinalPrice(String appointmentId, int amountTenge) async => Payment.fromJson(await _t.object(
      'POST', '/partner/appointments/$appointmentId/final-price', body: {'amountTenge': amountTenge}));

  Future<SalonReview> appointmentReview(String id) async =>
      SalonReview.fromJson(await _t.object('GET', '/partner/appointments/$id/review'));

  // Services.
  Future<List<SalonService>> services() => _t.list('/partner/services', SalonService.fromJson);

  Future<List<Category>> categories(String lang) => _t.list('/catalog/categories', Category.fromJson, query: {'lang': lang});

  /// The catalog text of an active service in [lang] (it falls back to Russian); 404 for a hidden one.
  Future<SalonService> catalogService(String id, String lang) async =>
      SalonService.fromJson(await _t.object('GET', '/catalog/services/$id', query: {'lang': lang}));

  Future<void> saveService(String? id, Map<String, Object?> body) =>
      _t.call(id == null ? 'POST' : 'PUT', id == null ? '/partner/services' : '/partner/services/$id', body: body);

  /// Who performs the service; an empty list means every specialist of the salon.
  Future<List<String>> serviceSpecialists(String serviceId) async =>
      _ids(await _t.object('GET', '/partner/services/$serviceId/specialists'));

  Future<List<String>> saveServiceSpecialists(String serviceId, List<String> specialistIds) async => _ids(
      await _t.object('PUT', '/partner/services/$serviceId/specialists', body: {'specialistIds': specialistIds}));

  static List<String> _ids(Map<String, dynamic> j) => [...(j['specialistIds'] as List).cast<String>()];

  // Team.
  Future<List<Specialist>> specialists() => _t.list('/partner/specialists', Specialist.fromJson);

  Future<Specialist> addSpecialist(String name) async =>
      Specialist.fromJson(await _t.object('POST', '/partner/specialists', body: {'name': name}));

  Future<void> updateSpecialist(String id, {required String name, required bool active}) =>
      _t.call('PUT', '/partner/specialists/$id', body: {'name': name, 'active': active});

  Future<void> setAvailable(String id, bool available) =>
      _t.call('PUT', '/partner/specialists/$id/availability', body: {'available': available});

  Future<Invite> invite(String id) async => Invite.fromJson(await _t.object('POST', '/partner/specialists/$id/invite'));

  Future<void> revokeInvite(String id) => _t.call('DELETE', '/partner/specialists/$id/invite');

  Future<void> unlinkAccount(String id) => _t.call('DELETE', '/partner/specialists/$id/account');

  Future<SpecialistSchedule> specialistSchedule(String id) async =>
      SpecialistSchedule.fromJson(await _t.object('GET', '/partner/specialists/$id/schedule'));

  Future<void> saveSpecialistSchedule(String id, SpecialistSchedule week) => _t.call(
      'PUT', '/partner/specialists/$id/schedule',
      body: {'days': [for (final d in week.days) d.toJson()], 'breaks': [for (final d in week.breaks) d.toJson()]});

  Future<List<TimeOff>> timeOffs(String specialistId) => _t.list('/partner/specialists/$specialistId/time-off', TimeOff.fromJson);

  Future<void> addTimeOff(String specialistId, DateTime from, DateTime to, String? reason) => _t.call(
      'POST', '/partner/specialists/$specialistId/time-off',
      body: {'startsAt': CityTime.toWire(from), 'endsAt': CityTime.toWire(to), 'reason': reason});

  Future<void> deleteTimeOff(String specialistId, String id) => _t.call('DELETE', '/partner/specialists/$specialistId/time-off/$id');

  // Images: the server reserves an upload URL, the app PUTs the bytes there, then confirms the revision.
  Future<List<GalleryImage>> gallery(String serviceId) => _t.list('/partner/services/$serviceId/gallery', GalleryImage.fromJson);

  Future<ImageTicket> prepareImage(ImageTarget target, String contentType, int sizeBytes) async => ImageTicket.fromJson(
      await _t.object('POST', '/partner${target.path}', body: {'contentType': contentType, 'sizeBytes': sizeBytes}));

  Future<void> confirmImage(ImageTarget target, String contentType, int sizeBytes, String revision) => _t.call(
      'POST', '/partner${target.path}/confirm', body: {'contentType': contentType, 'sizeBytes': sizeBytes, 'revision': revision});

  Future<void> removeGalleryImage(String serviceId, String imageId) => _t.call('DELETE', '/partner/services/$serviceId/gallery/$imageId');

  // Notifications (derived from appointment events).
  Future<BeautyFeed> notifications() async => BeautyFeed.fromJson(await _t.object('GET', '/partner/notifications'));

  Future<void> markNotificationsRead() => _t.call('POST', '/partner/notifications/read');
}
