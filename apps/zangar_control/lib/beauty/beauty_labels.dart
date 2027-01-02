import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';

String priceOf(Strings s, Appointment a) => '${a.priceFrom ? '${s['priceFromPrefix']} ' : ''}${formatTenge(a.price)}';

String paymentLabel(Strings s, Appointment a) {
  if (a.status == 'cancelled' || a.status == 'declined' || a.status == 'no_show') return '—';
  return switch (a.paymentStatus) {
    'succeeded' => s['beautyPayConfirmed'],
    'disputed' => s['beautyPayDisputed'],
    'created' || 'processing' when a.paymentMethod != null => s['beautyMethod_${a.paymentMethod}'],
    _ => s['beautyPayNone'],
  };
}

/// Restricted by Control wins over the salon's own "switched off".
BeautyPill salonPill(Strings s, ControlSalon salon) => salon.suspended
    ? BeautyPill(s['beautyRestrictedOne'], ZStatusKind.danger)
    : salon.active
        ? BeautyPill(s['beautyActive'], ZStatusKind.success)
        : BeautyPill(s['beautyOff'], ZStatusKind.neutral);

/// The V3.1 status tag of a salon, same precedence as [salonPill].
PTag salonTag(Strings s, ControlSalon salon) => salon.suspended
    ? PTag(tone: PTone.danger, label: s['beautyRestrictedOne'])
    : salon.active
        ? PTag(tone: PTone.success, label: s['beautyActive'])
        : PTag(tone: PTone.neutral, label: s['beautyOff']);

/// The V3.1 status tag of an appointment; an unknown wire status is shown as is.
PTag appointmentTag(Strings s, String status) => PTag(
      tone: switch (status) {
        'pending' => PTone.warning,
        'confirmed' || 'assigned' || 'accepted' || 'in_progress' => PTone.info,
        'completed' => PTone.success,
        'declined' || 'no_show' => PTone.danger,
        _ => PTone.neutral,
      },
      label: beautyStatusLabel(s, status),
    );
