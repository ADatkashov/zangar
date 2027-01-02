import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../ui/amount_format.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';

/// "29 дек" of a city wall clock.
String beautyDate(Strings s, DateTime t) {
  final months = switch (s.lang) { 'kk' => monthsKk, 'en' => monthsEn, _ => monthsRu };
  return '${t.day} ${months[t.month - 1]}';
}

String priceOf(Strings s, Appointment a) => '${a.priceFrom ? '${s['priceFromPrefix']} ' : ''}${formatTenge(a.price)}';

/// The amount in the registry: a visit that will not take place has none (V3.1 127:248080).
String amountOf(Strings s, Appointment a) =>
    a.status == 'cancelled' || a.status == 'declined' || a.status == 'no_show' ? '—' : priceOf(s, a);

String paymentLabel(Strings s, Appointment a) {
  if (a.paymentStatus == 'disputed') return s['beautyPayDisputed'];
  if (a.paymentMethod != null) return s['beautyMethod_${a.paymentMethod}'];
  return s[a.paymentStatus == 'succeeded' ? 'beautyPayConfirmed' : 'beautyPayNone'];
}

/// "4,8" for the languages that write a decimal comma.
String beautyRating(Strings s, num value) {
  final text = value.toStringAsFixed(1);
  return s.lang == 'en' ? text : text.replaceAll('.', ',');
}

/// Restricted by Control wins over the salon's own "switched off".
PTag stateTag(Strings s, {required bool suspended, required bool active}) => suspended
    ? PTag(tone: PTone.warning, label: s['beautyRestrictedOne'])
    : active
        ? PTag(tone: PTone.success, label: s['beautyActive'])
        : PTag(tone: PTone.neutral, label: s['beautyOff']);

PTag salonTag(Strings s, ControlSalon salon) => stateTag(s, suspended: salon.suspended, active: salon.active);

/// The V3.1 status tag of an appointment. The phone list (127:252188) shortens the two longest words.
PTag appointmentTag(Strings s, String status, {bool short = false}) => PTag(
      tone: switch (status) {
        'pending' => PTone.warning,
        'confirmed' || 'assigned' || 'accepted' || 'in_progress' => PTone.info,
        'completed' => PTone.success,
        'declined' || 'no_show' => PTone.danger,
        _ => PTone.neutral,
      },
      label: switch (status) {
        'pending' when short => s['beautyShortPending'],
        'confirmed' when short => s['beautyShortConfirmed'],
        _ => beautyStatusLabel(s, status),
      },
    );
