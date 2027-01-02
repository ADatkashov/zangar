import 'package:flutter/services.dart';

import '../booking/booking_transport.dart' show BookingApiException;
import '../ui/strings.dart';

/// Codes are upper-case letters and digits; what the keyboard sends is normalised while typing.
final codeInputFormatters = <TextInputFormatter>[
  TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
  FilteringTextInputFormatter.deny(RegExp(r'\s')),
];

/// The localised reason of a refused code. Unknown codes and network failures get an honest general text.
String codeErrorText(Strings s, Object error) {
  if (error is! BookingApiException) return s['mktNoConnection'];
  if (error.code == 'promo_rate_limited') return s['mktErr_rate_limited'];
  return error.code == 'feature_disabled' ? s['mktErr_feature_disabled'] : s['mktNoConnection'];
}
