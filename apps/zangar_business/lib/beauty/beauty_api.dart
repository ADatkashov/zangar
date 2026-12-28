import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_design/zangar_design.dart' show CityTime;

import '../orders/orders_api.dart' show AuthorizedSend;
import 'appointment.dart';
import 'salon.dart';

/// A refused or failed Beauty request. [offline] means no answer arrived at all.
class BeautyException implements Exception {
  const BeautyException(this.code, {this.offline = false});
  final String code;
  final bool offline;

  @override
  String toString() => 'BeautyException($code)';
}

/// The salon side of the Beauty service (`/api/v1/partner/*` and the catalog reads it needs).
class BeautyApi {
  BeautyApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> _call(String method, String path, {Object? body, Map<String, Object?> query = const {}}) async {
    final params = <String, Object>{
      for (final e in query.entries)
        if (e.value != null) e.key: e.value is List ? [for (final v in e.value! as List) '$v'] : '${e.value}',
    };
    final uri = Uri.parse('$baseUrl/api/v1$path').replace(queryParameters: params.isEmpty ? null : params);
    final http.Response response;
    try {
      response = await send(() {
        final request = http.Request(method, uri)..headers['Accept'] = 'application/json';
        if (body != null) {
          request.headers['Content-Type'] = 'application/json';
          request.body = jsonEncode(body);
        }
        return request;
      }).timeout(timeout);
    } on Exception {
      throw const BeautyException('offline', offline: true);
    }
    Object? decoded;
    try {
      if (response.bodyBytes.isNotEmpty) decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      decoded = null;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return decoded;
    final code = decoded is Map ? decoded['code'] as String? : null;
    throw BeautyException(code ?? 'http_${response.statusCode}');
  }

  Future<Map<String, dynamic>> _object(String method, String path, {Object? body, Map<String, Object?> query = const {}}) async {
    final result = await _call(method, path, body: body, query: query);
    if (result is Map<String, dynamic>) return result;
    throw const BeautyException('invalid_response');
  }

  Future<List<T>> _list<T>(String path, T Function(Map<String, dynamic>) parse, {Map<String, Object?> query = const {}}) async {
    final result = await _call('GET', path, query: query);
    if (result is! List) throw const BeautyException('invalid_response');
    return [for (final item in result) parse(item as Map<String, dynamic>)];
  }

  // Salon.
  Future<Salon> salon() async => Salon.fromJson(await _object('GET', '/partner/me'));

  Future<Salon> saveSalon({required String name, String? address, num? latitude, num? longitude}) async => Salon.fromJson(
      await _object('PUT', '/partner/me', body: {'name': name, 'addressText': address, 'latitude': latitude, 'longitude': longitude}));

  Future<List<WorkingDay>> schedule() => _list('/partner/schedule', WorkingDay.fromJson);

  Future<void> saveSchedule(List<WorkingDay> days) =>
      _call('PUT', '/partner/schedule', body: {'days': [for (final d in days) d.toJson()]});

  Future<List<SalonReview>> reviews({required bool published}) =>
      _list('/partner/reviews', SalonReview.fromJson, query: {'published': published});

  // Appointments.
  Future<List<Appointment>> appointments() => _list('/partner/appointments', Appointment.fromJson);

  Future<Appointment> appointment(String id) async => Appointment.fromJson(await _object('GET', '/partner/appointments/$id'));

  /// A lifecycle action without a body: decline, cancel, start, complete or no-show.
  Future<Appointment> act(Appointment a, String action) async => Appointment.fromJson(await _object(
      'POST', '/partner/appointments/${a.id}/$action', query: {'expectedVersion': a.version}));

  Future<Appointment> confirm(Appointment a, {String? specialistId}) async => Appointment.fromJson(await _object(
      'POST', '/partner/appointments/${a.id}/confirm',
      body: specialistId == null ? null : {'specialistId': specialistId}, query: {'expectedVersion': a.version}));

  Future<Appointment> assign(Appointment a, String specialistId) async => Appointment.fromJson(await _object(
      'POST', '/partner/appointments/${a.id}/assign',
      body: {'specialistId': specialistId}, query: {'expectedVersion': a.version}));

  Future<Appointment> reschedule(Appointment a, DateTime slot, {String? specialistId}) async => Appointment.fromJson(await _object(
      'POST', '/partner/appointments/${a.id}/reschedule',
      body: {'slotStart': CityTime.toWire(slot), 'specialistId': specialistId}, query: {'expectedVersion': a.version}));

  Future<List<DateTime>> freeSlots(Appointment a, DateTime date, {String? specialistId}) async {
    String two(int n) => '$n'.padLeft(2, '0');
    final ids = [for (final item in a.items) item.serviceId];
    final slots = await _list('/catalog/services/${ids.isEmpty ? a.serviceId : ids.first}/slots', (j) => j, query: {
      'date': '${date.year}-${two(date.month)}-${two(date.day)}',
      'specialistId': specialistId,
      'serviceIds': ids.length > 1 ? ids : null,
    });
    return [for (final slot in slots) if (slot['available'] == true) CityTime.parse(slot['start'] as String)];
  }

  Future<Payment> payment(String appointmentId) async =>
      Payment.fromJson(await _object('GET', '/partner/appointments/$appointmentId/payment'));

  Future<Payment> confirmPayment(String appointmentId, int amountTenge) async => Payment.fromJson(await _object(
      'POST', '/partner/appointments/$appointmentId/payment/confirm', body: {'amountTenge': amountTenge}));

  Future<Payment> rejectPayment(String appointmentId, String reason) async => Payment.fromJson(
      await _object('POST', '/partner/appointments/$appointmentId/payment/reject', body: {'reason': reason}));

  Future<SalonReview> appointmentReview(String id) async =>
      SalonReview.fromJson(await _object('GET', '/partner/appointments/$id/review'));

  // Services.
  Future<List<SalonService>> services() => _list('/partner/services', SalonService.fromJson);

  Future<List<Category>> categories(String lang) => _list('/catalog/categories', Category.fromJson, query: {'lang': lang});

  /// The catalog text of an active service in [lang] (it falls back to Russian); 404 for a hidden one.
  Future<SalonService> catalogService(String id, String lang) async =>
      SalonService.fromJson(await _object('GET', '/catalog/services/$id', query: {'lang': lang}));

  Future<void> saveService(String? id, Map<String, Object?> body) =>
      _call(id == null ? 'POST' : 'PUT', id == null ? '/partner/services' : '/partner/services/$id', body: body);

  // Team.
  Future<List<Specialist>> specialists() => _list('/partner/specialists', Specialist.fromJson);

  Future<Specialist> addSpecialist(String name) async =>
      Specialist.fromJson(await _object('POST', '/partner/specialists', body: {'name': name}));

  Future<void> updateSpecialist(String id, {required String name, required bool active}) =>
      _call('PUT', '/partner/specialists/$id', body: {'name': name, 'active': active});

  Future<void> setAvailable(String id, bool available) =>
      _call('PUT', '/partner/specialists/$id/availability', body: {'available': available});

  Future<Invite> invite(String id) async => Invite.fromJson(await _object('POST', '/partner/specialists/$id/invite'));

  Future<void> revokeInvite(String id) => _call('DELETE', '/partner/specialists/$id/invite');

  Future<void> unlinkAccount(String id) => _call('DELETE', '/partner/specialists/$id/account');

  Future<List<TimeOff>> timeOffs(String specialistId) => _list('/partner/specialists/$specialistId/time-off', TimeOff.fromJson);

  Future<void> addTimeOff(String specialistId, DateTime from, DateTime to, String? reason) => _call(
      'POST', '/partner/specialists/$specialistId/time-off',
      body: {'startsAt': CityTime.toWire(from), 'endsAt': CityTime.toWire(to), 'reason': reason});

  Future<void> deleteTimeOff(String specialistId, String id) => _call('DELETE', '/partner/specialists/$specialistId/time-off/$id');
}
