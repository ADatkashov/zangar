import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/booking_wall_time.dart';
import '../booking/models.dart' show DisputeReason;
import '../checkout/checkout_common.dart' show networkImage;
import '../orders/orders_widgets.dart' show GradientPill, dateTimeText;
import '../ui/feedback_section.dart' show DisputeScreen;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payments_api.dart';

const paymentDangerColor = refDanger;

/// Status words of a payment; direct mode never calls a confirmation a bank verification.
String paymentStatusLabel(Strings s, PaymentIntent p) {
  if (p.direct && p.status == 'processing') return s['dpStatusAwaiting'];
  if (p.direct && p.status == 'succeeded') return s['dpStatusConfirmed'];
  return s['paySt_${p.status}'];
}

String paymentMethodLabel(Strings s, String kind) => s[paymentKinds.contains(kind) ? 'dpM_$kind' : 'dpM_other'];

String paymentWhen(Strings s, String iso) {
  if (DateTime.tryParse(iso) == null) return iso;
  return dateTimeText(s, bookingWallTime(iso));
}

/// Problems with a payment go through the order's existing dispute flow.
Future<void> openPaymentDispute(BuildContext context, String orderId) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => DisputeScreen(bookingId: orderId, initialReason: DisputeReason.price)),
    );

/// Header + scaled scrollable body shared by the payment screens.
class PaymentPage extends StatelessWidget {
  const PaymentPage({super.key, required this.title, required this.body});
  final String title;
  final WidgetBuilder body;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      backgroundColor: ZV31.of(context).bg,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              return Column(children: [
                ZCheckoutHeader(title: title, backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                Expanded(child: Builder(builder: body)),
              ]);
            }),
          );
        }),
      ),
    );
  }
}

class PaymentCard extends StatelessWidget {
  const PaymentCard({super.key, required this.child, this.tinted = false});
  final Widget child;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: tinted ? z.primarySoft : z.surface, borderRadius: BorderRadius.circular(z.radiusCard)),
      child: child,
    );
  }
}

class PaymentText extends StatelessWidget {
  const PaymentText(this.text, {super.key, this.size = 29, this.weight = FontWeight.w400, this.hint = false, this.color, this.center = false});
  final String text;

  /// Reference-canvas size; picks the V3.1 text style.
  final double size;
  final FontWeight weight;
  final bool hint;
  final bool center;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final strong = weight.value >= FontWeight.w600.value;
    final style = size >= 34
        ? ZV31Text.section
        : size >= 31
            ? ZV31Text.subtitle
            : size >= 29
                ? (strong ? ZV31Text.bodyStrong : ZV31Text.body)
                : (strong ? ZV31Text.label : ZV31Text.caption);
    return Text(text, textAlign: center ? TextAlign.center : null, style: style.copyWith(color: color ?? (hint ? z.inkMuted : z.ink)));
  }
}

/// A label and its value; they wrap onto two lines when the width or text size demands it.
class PaymentRow extends StatelessWidget {
  const PaymentRow(this.label, this.value, {super.key, this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(label, style: (strong ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(color: strong ? z.ink : z.inkMuted)),
          Text(value, style: (strong ? ZV31Text.title : ZV31Text.bodyStrong).copyWith(color: z.ink)),
        ],
      ),
    );
  }
}

/// The order being paid (reference 09): display data of the order card, never a source of the charge.
class PaymentServiceCard extends StatelessWidget {
  const PaymentServiceCard({
    super.key,
    required this.orderNumber,
    this.title,
    this.category,
    this.slotLabel,
    this.streetLabel,
    this.imageUrl,
  });

  final String orderNumber;
  final String? title;
  final String? category;
  final String? slotLabel;
  final String? streetLabel;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    Widget placeholder(IconData icon) => ColoredBox(color: z.primarySoft, child: Icon(icon, size: 28, color: z.onPrimarySoft));
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return PaymentCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(z.radiusThumb),
            child: SizedBox(
              width: 64,
              height: 64,
              child: title == null ? placeholder(Icons.receipt_long_outlined) : (networkImage(imageUrl) ?? placeholder(Icons.image_outlined)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title ?? s['payForOrder'].replaceFirst('{n}', orderNumber), style: ZV31Text.subtitle.copyWith(color: z.ink)),
                if (category != null) Text(category!, style: muted),
                if (slotLabel != null) Text(slotLabel!, style: muted),
                if (streetLabel != null) Text(streetLabel!, style: muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A text-style secondary action with a full 48 dp touch target.
class PaymentLink extends StatelessWidget {
  const PaymentLink({super.key, required this.label, required this.onTap, this.muted = false});
  final String label;
  final VoidCallback? onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Center(
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: muted ? z.inkMuted : null),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Load failure with a retry; never shows the raw exception.
class PaymentLoadFailed extends StatelessWidget {
  const PaymentLoadFailed({super.key, required this.retryKey, required this.onRetry});
  final Key retryKey;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(context.hpx(37)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          PaymentText(s['payLoadFailed'], size: 30, center: true),
          SizedBox(height: context.hpx(24)),
          GradientPill(key: retryKey, label: s['retry'], compact: true, onPressed: onRetry),
        ]),
      ),
    );
  }
}

/// "Refunded" line used wherever a confirmed return reduced the payment.
String? paymentRefundedLine(Strings s, PaymentIntent p) =>
    p.refundedTenge > 0 ? s['payRefundedAmount'].replaceFirst('{amount}', formatPrice(p.refundedTenge)) : null;
