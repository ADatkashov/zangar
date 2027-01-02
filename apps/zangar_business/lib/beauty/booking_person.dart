import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_strings.dart';
import 'salon_v31.dart';

/// Who the visit is for, when the server says, and who does it.
class BookingPerson extends StatelessWidget {
  const BookingPerson(this.visit, {super.key, this.onMaster});
  final Appointment visit;

  /// Another specialist for a visit already assigned. The frames draw no button for it, so the row itself opens it.
  final VoidCallback? onMaster;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final client = visit.clientName;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (client != null) ...[
        ZV31ListRow(
          leading: SalonInitials(client),
          title: client,
          subtitle: [s['client'], ?visit.clientPhoneMasked].join(' · '),
          showChevron: false,
        ),
        if (visit.clientContactSource == 'salon')
          Text(s['unverified'],
              key: const Key('client-unverified'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        const Divider(height: 1),
      ],
      ZV31ListRow(
        key: const Key('booking-master'),
        onTap: onMaster,
        icon: ZV31Glyph.user,
        title: visit.specialistName ?? (visit.specialistId == null ? s['anyMaster'] : s['noMaster']),
        subtitle: s['master'],
        showChevron: false,
      ),
    ]);
  }
}
