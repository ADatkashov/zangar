import 'package:zangar_design/zangar_design.dart';

import 'booking_transport.dart';

/// The wall clock of a server timestamp in the service city.
DateTime bookingWallTime(String iso) => CityTime.tryParse(iso) ?? (throw BookingApiException(200, 'bad_time'));
