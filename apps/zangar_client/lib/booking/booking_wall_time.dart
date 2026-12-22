import 'booking_transport.dart';

final _wallRe = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)');

DateTime bookingWallTime(String iso) {
  final m = _wallRe.firstMatch(iso);
  if (m == null) throw BookingApiException(200, 'bad_time');
  return DateTime(
    int.parse(m[1]!),
    int.parse(m[2]!),
    int.parse(m[3]!),
    int.parse(m[4]!),
    int.parse(m[5]!),
  );
}
