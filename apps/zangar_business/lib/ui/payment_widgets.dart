import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../payments/payment_models.dart';
import 'biz_colors.dart';
import 'price_format.dart';
import 'strings.dart';

/// Accent of the Business references, theme-aware (the light violet of the dark theme stays readable).
Color payAccent(BuildContext context) => ZangarColors.of(context).primary;
/// Lilac panel of the references; the dark variant stays deep enough for muted text.
Color payTint(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? BizColors.brandSurfaceDark : ZangarColors.of(context).primaryContainer;

String payMethodLabel(Strings s, String? method) =>
    method == null ? s['payMethodNone'] : s['payMethod_${paymentMethods.contains(method) ? method : 'other'}'];

String payStatusLabel(Strings s, String? status) => s[switch (status) {
  null => 'payStatus_none',
  'created' || 'processing' || 'succeeded' || 'failed' || 'cancelled' || 'refunded' || 'partially_refunded' => 'payStatus_$status',
  _ => 'payStatus_unknown',
}];

String payReturnStateLabel(Strings s, String state) => s[switch (state) {
  'requested' || 'sent' || 'confirmed' || 'rejected' || 'cancelled' => 'payReturnState_$state',
  _ => 'payReturnState_unknown',
}];

String payEventLabel(Strings s, String type) {
  final name = type.startsWith('payment.') ? type.substring(8) : type;
  return s[switch (name) {
    'created' || 'method_changed' || 'claimed' || 'confirmed' || 'rejected' || 'cancelled' || 'return_requested' || 'return_sent' || 'return_confirmed' || 'return_rejected' || 'return_cancelled' => 'payEvent_$name',
    _ => 'payEvent_other',
  }];
}

String payErrorText(Strings s, Object error) {
  if (error is OrdersApiException) {
    const known = {'amount_mismatch', 'invalid_state', 'self_confirmation', 'insufficient_role', 'payment_method_unavailable'};
    if (known.contains(error.code)) return s['payErr_${error.code}'];
  }
  return s['payErr_generic'];
}

String payLoadErrorBody(Strings s, Object? error) =>
    payRoleRefused(error) ? s['payErr_insufficient_role'] : s['loadFailedBody'];

/// The role may not see payments at all: a retry cannot help.
bool payRoleRefused(Object? error) => error is OrdersApiException && error.status == 403;

String payMoment(Strings s, DateTime t) => formatDayTime(s, t);

/// A random v4 UUID for `Idempotency-Key`.
String newIdempotencyKey() {
  final random = Random.secure();
  final b = [for (var i = 0; i < 16; i++) random.nextInt(256)];
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// White reference card (20dp radius).
class PayCard extends StatelessWidget {
  const PayCard({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: ZangarColors.of(context).card,
    elevation: 1,
    shadowColor: Colors.black.withValues(alpha: 0.06),
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: child),
    ),
  );
}

/// Label on the left, value on the right; wraps instead of overflowing with large text.
class PayRow extends StatelessWidget {
  const PayRow(this.label, this.value, {super.key, this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: ZSpace.md,
          children: [
            Text(label, style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
            Text(value, style: (strong ? t.titleLarge : t.titleSmall)?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class PayPill extends StatelessWidget {
  const PayPill({super.key, required this.status, required this.label});
  final String? status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final colors = switch (status) {
      'processing' || 'requested' || 'sent' || 'rejected' => z.pending,
      'succeeded' || 'confirmed' => z.success,
      'created' => z.confirmed,
      _ => z.neutral,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(color: colors.bg, borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: colors.fg, fontWeight: FontWeight.w600)),
    );
  }
}

/// Muted explanatory line with a leading icon.
class PayNote extends StatelessWidget {
  const PayNote(this.text, {super.key, this.icon = Icons.info_outline});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZSpace.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: payAccent(context)),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
      ],
    ),
  );
}

/// Amount the server answered, or an honest dash.
String payAmountText(int? amount) => amount == null ? '—' : formatPrice(amount);
