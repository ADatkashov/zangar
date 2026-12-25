import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Shared confirmation for request decisions from the queue and detail.
/// Confirming acceptance uses the ref-19 bottom sheet (deadline + cost from
/// the order itself); other actions keep the plain dialog.
Future<bool> confirmOrderAction(BuildContext context, OrderAction action, {Order? order}) async {
  final s = Strings.of(context);
  final key = action.name;
  if (action == OrderAction.confirm && order != null) {
    final yes = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => _ConfirmAcceptSheet(order: order),
    );
    return yes == true;
  }
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(s['${key}Title']),
      content: Text(s['${key}Body']),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['back'])),
        TextButton(key: Key('$key-confirm'), onPressed: () => Navigator.pop(context, true), child: Text(s['${key}Confirm'])),
      ],
    ),
  );
  return yes == true;
}

/// The localized sentence with the order number set in bold.
TextSpan _boldNumber(String template, String number) {
  final parts = template.split('{number}');
  return TextSpan(
    children: [
      for (var i = 0; i < parts.length; i++) ...[
        if (i > 0) TextSpan(text: number, style: const TextStyle(fontWeight: FontWeight.w700)),
        TextSpan(text: parts[i]),
      ],
    ],
  );
}

/// Ref-19 acceptance sheet: violet check emblem, the order number in the
/// body, and a lilac tile with the execution deadline (slot end) and cost.
class _ConfirmAcceptSheet extends StatelessWidget {
  const _ConfirmAcceptSheet({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final deadline = formatDayTime(s, order.slot.add(Duration(minutes: order.slotMinutes ?? 0)));
    final price = priceText(s, order);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: const BoxDecoration(color: BizColors.brand, shape: BoxShape.circle),
                    child: const Icon(Icons.check, size: 48, color: Colors.white),
                  ),
                ),
              ),
            ),
            const SizedBox(height: ZSpace.lg),
            Text(
              s['confirmTitle'],
              key: const Key('confirm-sheet-title'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, fontSize: 26),
            ),
            const SizedBox(height: ZSpace.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.lg),
              child: Text.rich(
                _boldNumber(s['confirmBodyOrder'], order.orderNumber),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(color: colors.ink, fontSize: 18, height: 1.5),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.lg),
              decoration: BoxDecoration(
                color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_outlined, color: BizColors.brand, size: 22),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['confirmDeadline'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                        Text(deadline, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  if (price != null) ...[
                    Container(width: 1, height: 36, color: colors.outline.withValues(alpha: 0.7)),
                    const SizedBox(width: ZSpace.md),
                    const Icon(Icons.account_balance_wallet_outlined, color: BizColors.brand, size: 22),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s['confirmCost'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                          Text(price, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: ZSpace.lg),
            FilledButton(
              key: const Key('confirm-confirm'),
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18)),
              child: Text(s['confirmAccept']),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(
              key: const Key('confirm-cancel'),
              onPressed: () => Navigator.pop(context, false),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18)),
              child: Text(s['cancel']),
            ),
          ],
        ),
      ),
    );
  }
}
