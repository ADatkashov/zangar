import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

void main() {
  late List<http.Request> sent;
  late Object answer;

  Future<http.Response> send(http.BaseRequest Function() build) async {
    sent.add(build() as http.Request);
    return http.Response(jsonEncode(answer), 200);
  }

  setUp(() => sent = []);

  Map<String, Object?> visit(String? status, {int? agreed, String state = 'in_progress'}) => {
        'id': '1', 'appointmentNumber': 'BK-1', 'status': state, 'serviceId': 's', 'serviceTitle': 'Colour',
        'priceType': 'from', 'priceFromTenge': 5000, 'durationMinutes': 60, 'version': 1, 'discountTenge': 500,
        'slotStart': '2026-12-30T10:00:00+05:00', 'slotEnd': '2026-12-30T11:00:00+05:00',
        'finalPriceTenge': status == null ? null : 8000, 'finalPriceStatus': status,
        'agreedPriceTenge': agreed,
      };

  test('only an agreed amount changes what is due', () {
    expect(Appointment.fromJson(visit(null)).payable, 4500);
    expect(Appointment.fromJson(visit('proposed')).payable, 4500);
    expect(Appointment.fromJson(visit('proposed')).finalPriceWaiting, isTrue);
    expect(Appointment.fromJson(visit('declined')).payable, 4500);
    expect(Appointment.fromJson(visit('accepted', agreed: 8000)).payable, 7500);
    expect(Appointment.fromJson(visit('declined', agreed: 7000)).payable, 6500);
    expect(Appointment.fromJson(visit('proposed', state: 'completed')).finalPriceWaiting, isFalse);
  });

  test('the salon proposes, lists specialists of a service and saves them', () async {
    final api = BeautyApi(baseUrl: 'https://beauty.test', send: send);
    answer = {'status': 'created', 'method': 'cash', 'amountTenge': 5000, 'finalPriceTenge': 8000, 'finalPriceStatus': 'proposed'};
    final payment = await api.proposeFinalPrice('1', 8000);
    expect((payment.amount, payment.finalPrice, payment.finalPriceStatus), (5000, 8000, 'proposed'));
    expect(sent.last.url.path, '/api/v1/partner/appointments/1/final-price');
    expect(jsonDecode(sent.last.body), {'amountTenge': 8000});

    answer = {'specialistIds': ['a']};
    expect(await api.serviceSpecialists('s'), ['a']);
    expect(await api.saveServiceSpecialists('s', ['a']), ['a']);
    expect('${sent.last.method} ${sent.last.url.path}', 'PUT /api/v1/partner/services/s/specialists');
  });

  test('the client answers the amount it saw', () async {
    final api = ClientBeautyApi(BeautyTransport(baseUrl: 'https://beauty.test', send: send));
    answer = {'status': 'created', 'method': 'cash', 'amountTenge': 8000};
    await api.answerFinalPrice('1', 8000, accept: true);
    expect(sent.last.url.path, '/api/v1/consumer/appointments/1/final-price/accept');
    await api.answerFinalPrice('1', 8000, accept: false);
    expect(sent.last.url.path, '/api/v1/consumer/appointments/1/final-price/decline');
  });
}
