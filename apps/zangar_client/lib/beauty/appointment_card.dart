import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final a = appointment.visit;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), 0, u(40), u(26)),
      child: BeautyCard(
        key: Key('beauty-order-${a.id}'),
        onTap: () => openAppointment(Navigator.of(context), store, a.id),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(appointment.partnerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), weight: FontWeight.w700, color: c.accent))),
            SizedBox(width: u(12)),
            BeautyStatus(status: a.status),
          ]),
          SizedBox(height: u(10)),
          Text(a.fullTitle, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.2)),
          SizedBox(height: u(10)),
          Text(visitTimeText(s, a.start), style: zHomeText(size: u(28), color: c.ink)),
          if (a.specialistName != null) Text(a.specialistName!, style: zHomeText(size: u(26), color: c.hint)),
          SizedBox(height: u(12)),
          Text(priceText(s, a.payable, from: showsFrom(a)), style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.price)),
        ]),
      ),
    );
  }
}
