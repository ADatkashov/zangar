import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'orders_models.dart';

/// The estimate and the completion act of the order; a document that is not issued says so.
class OrderDocumentList extends StatelessWidget {
  const OrderDocumentList({super.key, required this.docs, required this.onEstimate});
  final List<OrderDocument>? docs;
  final VoidCallback onEstimate;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    if (docs == null) return Padding(padding: EdgeInsets.all(u(30)), child: const Center(child: CircularProgressIndicator()));
    Widget row(String type, String title) {
      final doc = docs!.where((d) => d.type == type).firstOrNull;
      final ok = doc != null && doc.available;
      return Semantics(
        button: ok,
        label: ok ? '$title, ${s['orHDocOpen']}' : '$title, ${s['orHDocNotIssued']}',
        excludeSemantics: true,
        child: InkWell(
          key: Key('doc-$type'),
          borderRadius: BorderRadius.circular(u(28)),
          onTap: ok && type == 'estimate' ? onEstimate : null,
          child: Container(
            constraints: BoxConstraints(minHeight: u(120)),
            padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(16)),
            child: Row(children: [
              Icon(Icons.description_outlined, color: ok ? c.accent : c.hint, size: u(54)),
              SizedBox(width: u(24)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(title, style: zHomeText(size: u(32), weight: FontWeight.w700, color: c.ink)),
                  Text(ok ? (doc.total != null ? formatPrice(doc.total!) : s['orHDocOpen']) : s['orHDocNotIssued'], style: zHomeText(size: u(26), color: c.hint)),
                ]),
              ),
              if (ok && type == 'estimate') Icon(Icons.chevron_right_rounded, color: c.hint, size: u(48)),
            ]),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Container(
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
        child: Column(children: [row('estimate', s['orHDocEstimate']), Divider(height: 1, color: c.cardBorder), row('completion_act', s['orHDocAct'])]),
      ),
    );
  }
}
