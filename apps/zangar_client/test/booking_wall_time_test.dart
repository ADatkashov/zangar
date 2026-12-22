import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/booking/booking_transport.dart';
import 'package:zangar_client/booking/booking_wall_time.dart';

void main() {
  test('the booking clock keeps server wall minutes across midnight', () {
    expect(
      bookingWallTime('2026-01-01T00:05:43+05:00'),
      DateTime(2026, 1, 1, 0, 5),
    );
  });

  test('a missing time keeps the transport error contract', () {
    expect(
      () => bookingWallTime('2026-01-01'),
      throwsA(
        isA<BookingApiException>()
            .having((e) => e.status, 'status', 200)
            .having((e) => e.code, 'code', 'bad_time'),
      ),
    );
  });
}
