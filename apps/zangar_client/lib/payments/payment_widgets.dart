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
import 'payment_brand.dart';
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
      backgroundColor: ZHomeColors.of(context).page,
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
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: tinted ? BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(32))) : paymentCardDecoration(context),
      child: child,
    );
  }
}

class PaymentText extends StatelessWidget {
  const PaymentText(this.text, {super.key, this.size = 29, this.weight = FontWeight.w400, this.hint = false, this.color, this.center = false});
  final String text;
  final double size;
  final FontWeight weight;
  final bool hint;
  final bool center;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    return Text(
      text,
      textAlign: center ? TextAlign.center : null,
      style: zHomeText(size: context.hpx(size), weight: weight, color: color ?? (hint ? c.hint : c.ink), height: 1.3),
    );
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
    final c = ZHomeColors.of(context);
    final size = strong ? 31.0 : 29.0;
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: context.hpx(16),
        children: [
          PaymentText(label, size: size, weight: strong ? FontWeight.w800 : FontWeight.w400),
          PaymentText(value, size: size, weight: strong ? FontWeight.w800 : FontWeight.w600, color: strong ? c.accent : null),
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

  Widget _fact(BuildContext context, IconData icon, String text) => Padding(
        padding: EdgeInsets.only(top: context.hpx(10)),
        child: Row(children: [
          Icon(icon, size: context.hpx(34), color: ZHomeColors.of(context).icon),
          SizedBox(width: context.hpx(12)),
          Expanded(child: PaymentText(text, size: 28)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    Widget placeholder(IconData icon) => ColoredBox(color: c.tile, child: Icon(icon, size: u(64), color: c.accent));
    return PaymentCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(u(24)),
            child: SizedBox(
              width: u(210),
              height: u(176),
              child: title == null ? placeholder(Icons.receipt_long_outlined) : (networkImage(imageUrl) ?? placeholder(Icons.image_outlined)),
            ),
          ),
          SizedBox(width: u(28)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PaymentText(title ?? s['payForOrder'].replaceFirst('{n}', orderNumber), size: 32, weight: FontWeight.w800),
                if (category != null) PaymentText(category!, size: 28, weight: FontWeight.w600, color: c.accent),
                if (slotLabel != null) _fact(context, Icons.calendar_month_outlined, slotLabel!),
                if (streetLabel != null) _fact(context, Icons.location_on_outlined, streetLabel!),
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
    final c = ZHomeColors.of(context);
    return Center(
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        child: PaymentText(label, size: 28, weight: FontWeight.w700, color: muted ? c.hint : c.accent, center: true),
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
