import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_strings.dart';

/// Who the visit is for, when the server says, and who does it.
class BookingPerson extends StatelessWidget {
  const BookingPerson(this.visit, {super.key});
  final Appointment visit;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final client = visit.clientName;
    final master = visit.specialistName ?? s['noMaster'];
    final muted = t.bodySmall?.copyWith(color: z.muted);
    return Row(children: [
      CircleAvatar(
        backgroundColor: z.primaryContainer,
        foregroundColor: z.primary,
        child: Text((client ?? visit.specialistName ?? '?').characters.first),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(client ?? master, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(
              client != null
                  ? '${s['client']} · $master'
                  : (visit.specialistId == null ? s['anyMaster'] : s['master']),
              style: muted),
          if (visit.clientPhoneMasked != null) Text(visit.clientPhoneMasked!, style: muted),
          if (visit.clientContactSource == 'salon') Text(s['unverified'], key: const Key('client-unverified'), style: muted),
        ]),
      ),
    ]);
  }
}
