import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime, weekdayShort;
import 'appointment_screen.dart' show openAppointment;
import 'beauty_store.dart';
import 'beauty_status.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';

/// A salon visit in the unified "Заказы" tab.
class BeautyOrderCard extends StatelessWidget {
  const BeautyOrderCard({super.key, required this.store, required this.appointment});
  final BeautyStore store;
  final ClientAppointment appointment;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        final a = appointment.visit;
        final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: BeautyCard(
            key: Key('beauty-order-${a.id}'),
            onTap: () => openAppointment(Navigator.of(context), store, a.id),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 4, children: [
                BeautyStatus(status: a.status),
                Text('${weekdayShort(s.lang, a.start)} ${formatDayShort(s.lang, a.start)}, ${formatTime(a.start)}', style: ZV31Text.captionStrong.copyWith(color: z.ink)),
              ]),
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
                Text(a.fullTitle, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                Text(priceText(s, a.payable, from: showsFrom(a)), style: ZV31Text.subtitle.copyWith(color: z.ink)),
              ]),
              Text([appointment.partnerName, s['beOrderBeauty'], ?a.specialistName].join(' · '), style: muted),
            ]),
          ),
        );
      });
}
