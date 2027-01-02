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

/// A salon visit in the unified "Заказы" tab.
class BeautyOrderCard extends StatelessWidget {
  const BeautyOrderCard({super.key, required this.store, required this.appointment});
  final BeautyStore store;
  final ClientAppointment appointment;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final a = appointment.visit;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: ZV31OrderCard(
            key: Key('beauty-order-${a.id}'),
            status: beautyStatusTag(s, a.status),
            time: '${weekdayShort(s.lang, a.start)} ${formatDayShort(s.lang, a.start)}, ${formatTime(a.start)}',
            title: a.fullTitle,
            price: priceText(s, a.payable, from: showsFrom(a)),
            meta: [appointment.partnerName, s['beOrderBeauty'], ?a.specialistName].join(' · '),
            onTap: () => openAppointment(Navigator.of(context), store, a.id),
          ),
        );
      });
}
