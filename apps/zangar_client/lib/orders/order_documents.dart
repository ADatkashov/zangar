import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountGlyph;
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
    final z = ZV31.of(context);
    if (docs == null) return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()));
    Widget row(String type, String title) {
      final doc = docs!.where((d) => d.type == type).firstOrNull;
      final ok = doc != null && doc.available;
      return Semantics(
        button: ok,
        label: ok ? '$title, ${s['orHDocOpen']}' : '$title, ${s['orHDocNotIssued']}',
        onTap: ok && type == 'estimate' ? onEstimate : null,
        excludeSemantics: true,
        child: ZV31ListRow(
          key: Key('doc-$type'),
          leading: AccountGlyph(icon: Icons.description_outlined, color: ok ? z.ink : z.inkMuted),
          title: title,
          subtitle: ok ? (doc.total != null ? formatPrice(doc.total!) : s['orHDocOpen']) : s['orHDocNotIssued'],
          onTap: ok && type == 'estimate' ? onEstimate : null,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(children: [row('estimate', s['orHDocEstimate']), row('completion_act', s['orHDocAct'])]),
    );
  }
}
