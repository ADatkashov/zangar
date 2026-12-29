import 'package:zangar_design/zangar_design.dart' show CityTime;

import 'appointment.dart';
import 'core.dart';
import 'salon.dart';

/// The salon side of the Beauty service (`/api/v1/partner/*` and the catalog reads it needs).
class BeautyApi {
  BeautyApi({required String baseUrl, required BeautySend send, Duration timeout = const Duration(seconds: 100)})
      : _t = BeautyTransport(baseUrl: baseUrl, send: send, timeout: timeout);

  final BeautyTransport _t;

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
  static const _maxPages = 50;

  /// Appointments of the salon, narrowed to [from]..[to] (city dates) by a server that filters; an older server ignores
  /// the dates and answers one plain list. A paged `{items, nextCursor}` answer is followed to its end.
  Future<AppointmentList> appointmentList({DateTime? from, DateTime? to}) async {
    final items = <Appointment>[];
    String? cursor;
    for (var page = 0; page < _maxPages; page++) {
      final result = await _t.call('GET', '/partner/appointments',
          query: {'from': from == null ? null : _date(from), 'to': to == null ? null : _date(to), 'cursor': cursor});
      final paged = result is Map<String, dynamic> ? result : null;
      final rows = paged == null ? result : paged['items'];
      if (rows is! List) throw const BeautyException('invalid_response');
      items.addAll([for (final row in rows) Appointment.fromJson(row as Map<String, dynamic>)]);
      if (paged == null) return AppointmentList(items, truncated: rows.length >= listCap);
      cursor = paged['nextCursor'] as String?;
      if (cursor == null) return AppointmentList(items);
    }
    return AppointmentList(items, truncated: true);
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

  Future<List<DateTime>> freeSlots(Appointment a, DateTime date, {String? specialistId}) async {
    final ids = [for (final item in a.items) item.serviceId];
    final slots = await _t.list('/catalog/services/${ids.isEmpty ? a.serviceId : ids.first}/slots', (j) => j, query: {
      'date': _date(date),
      'specialistId': specialistId,
      'serviceIds': ids.length > 1 ? ids : null,
    });
    return [for (final slot in slots) if (slot['available'] == true) CityTime.parse(slot['start'] as String)];
  }

  Future<Payment> payment(String appointmentId) async =>
      Payment.fromJson(await _t.object('GET', '/partner/appointments/$appointmentId/payment'));

  Future<Payment> confirmPayment(String appointmentId, int amountTenge) async => Payment.fromJson(await _t.object(
      'POST', '/partner/appointments/$appointmentId/payment/confirm', body: {'amountTenge': amountTenge}));

  Future<Payment> rejectPayment(String appointmentId, String reason) async => Payment.fromJson(
      await _t.object('POST', '/partner/appointments/$appointmentId/payment/reject', body: {'reason': reason}));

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
