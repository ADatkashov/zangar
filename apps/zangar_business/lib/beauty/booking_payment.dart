import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'text_prompt.dart';

/// Why a claimed payment did not arrive; null when the salon goes back.
Future<String?> askWhyNotReceived(BuildContext context) {
  final s = BeautyStrings.of(context);
  return promptText(context, title: s['notReceived'], label: s['reason'], action: s['notReceived'], maxLength: 300);
}

/// Direct payment of a completed visit as the salon sees it; confirming and rejecting are at the bottom of the screen.
class BookingPayment extends StatelessWidget {
  const BookingPayment({super.key, required this.payment, this.commission});
  final Payment payment;

  /// ZANGAR's commission on this payment; null when the server does not send it.
  final int? commission;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final p = payment;
    final claimed = p.status == 'processing';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
      if (claimed) ZV31Banner(title: s['p_processing'], text: s['claimNote'], glyph: ZV31Glyph.money),
      if (!claimed) ZV31SummaryLine(label: s['payment'], value: s['p_${p.status}']),
      if (p.method != null) ZV31SummaryLine(label: s['method'], value: s['m_${p.method}']),
      ZV31SummaryLine(label: s['amount'], value: money(p.amount), total: true),
      if (commission != null)
        ZV31SummaryLine(label: s['zangarFee'], value: commission == 0 ? '0%' : money(commission!)),
      if (p.rejectionReason != null) ZV31SummaryLine(label: s['reason'], value: p.rejectionReason!),
    ]);
  }
}
