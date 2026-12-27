import 'strings.dart';

String disputeReasonLabel(Strings s, String reason) => switch (reason) {
  'price' => s['reasonPrice'],
  'quality' => s['reasonQuality'],
  'no_show' => s['reasonNoShow'],
  'damage' => s['reasonDamage'],
  _ => s['reasonOther'],
};
