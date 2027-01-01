import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
import 'strings.dart';

/// Rows and blocks shared by the V3.1 order screens.

/// Service, number, state, time and price at the top of an order.
class OrderHeadline extends StatelessWidget {
  const OrderHeadline({super.key, required this.order, required this.badge, required this.when, this.price});

  /// Replaces the creation price with the one in force.
  final String? price;
  final Order order;
  final Widget badge;
  final String when;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final price = this.price ?? priceText(s, order);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
        badge,
        if (order.orderNumber.isNotEmpty) Text('№${order.orderNumber}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ]),
      const SizedBox(height: 8),
      Text(order.serviceTitle, style: ZV31Text.title.copyWith(color: z.ink)),
      const SizedBox(height: 4),
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
        Text(when, style: ZV31Text.body.copyWith(color: z.inkMuted)),
        if (price != null) Text(price, key: const Key('order-price'), style: ZV31Text.section.copyWith(color: z.ink)),
      ]),
      if (order.urgent || order.materialsNeeded) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          if (order.urgent) ZStatusBadge(kind: ZStatusKind.danger, label: s['urgentOrder']),
          if (order.materialsNeeded) ZStatusBadge(kind: ZStatusKind.neutral, label: s['materialsNeeded']),
        ]),
      ],
    ]);
  }
}

/// The five segments of the order's way: accepted, assigned, on the way or on site, working, done.
class OrderProgress extends StatelessWidget {
  const OrderProgress({super.key, required this.done, required this.label});
  final int done;
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 12),
      ExcludeSemantics(
        child: Row(children: [
          for (var i = 0; i < 5; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: Container(height: 6, decoration: BoxDecoration(color: i < done ? z.primary : z.disabledBg, borderRadius: BorderRadius.circular(3)))),
          ],
        ]),
      ),
      const SizedBox(height: 8),
      Text(label, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
    ]);
  }
}

/// A row with its own [action] button next to it; the button stays a separate control for screen readers.
class OrderRow extends StatelessWidget {
  const OrderRow({super.key, this.rowKey, required this.leading, required this.title, this.titleKey, this.subtitle, this.onTap, this.action});

  /// The key of the pressable row itself.
  final Key? rowKey;
  final Widget leading;
  final String title;
  final Key? titleKey;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final row = MergeSemantics(
      child: InkWell(
        key: rowKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, key: titleKey, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
            ),
            if (onTap != null) ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
          ]),
        ),
      ),
    );
    return action == null ? row : Row(children: [Expanded(child: row), action!]);
  }
}

class OrderAvatar extends StatelessWidget {
  const OrderAvatar(this.name, {super.key});
  final String name;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final initials = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
    return CircleAvatar(radius: 20, backgroundColor: z.primarySoft, child: Text(initials, style: ZV31Text.bodyStrong.copyWith(color: z.onPrimarySoft)));
  }
}

/// The customer with the platform call; the company never sees the number.
class OrderCustomerRow extends StatelessWidget {
  const OrderCustomerRow({super.key, required this.order, required this.busy, required this.onCall, required this.callMessage});
  final Order order;
  final bool busy;
  final VoidCallback onCall;
  final String? callMessage;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final canCall = PartnerAccessScope.of(context).canWriteJob;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Semantics(
        // The identifier is a test hook for the DEV capture.
        identifier: canCall ? 'order-call-customer' : null,
        child: OrderRow(
          rowKey: Key(canCall ? 'order-call-customer' : 'order-customer-row'),
          leading: const OrderIconTile(Icons.call_outlined),
          title: order.customerName!,
          titleKey: const Key('order-customer'),
          subtitle: canCall ? s['customerCallHint'] : s['customer'],
          onTap: canCall && !busy ? onCall : null,
        ),
      ),
      if (callMessage != null) Text(callMessage!, key: const Key('order-call-message'), style: ZV31Text.bodyStrong.copyWith(color: ZV31.of(context).ink)),
    ]);
  }
}

/// The address opens the job site in a maps app; a stored point also offers the route while somebody drives there.
class OrderAddressRow extends StatelessWidget {
  const OrderAddressRow({super.key, required this.order, this.route = true});
  final Order order;
  final bool route;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final point = MapDestination.tryParse(order.latitude, order.longitude);
    final address = order.street.trim().isEmpty ? null : orderAddress(s, order);
    VoidCallback? open(MapAction action) =>
        point == null && address == null ? null : () => openInMaps(context, action: action, destination: point, address: address);
    return OrderRow(
      rowKey: const Key('order-address'),
      leading: const OrderIconTile(Icons.location_on_outlined),
      title: address ?? s['address'],
      subtitle: s['openOnMapHint'],
      onTap: open(MapAction.show),
      action: !route || point == null
          ? null
          : IconButton(key: const Key('map-route'), tooltip: s['buildRoute'], onPressed: open(MapAction.route), icon: Icon(Icons.directions_outlined, color: ZV31.of(context).primary)),
    );
  }
}

/// The customer's own words.
class OrderNote extends StatelessWidget {
  const OrderNote(this.note, {super.key});
  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = note?.trim() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OrderTextBlock(
        key: const Key('order-note'),
        label: Strings.of(context)['customerComment'],
        children: [Text(text, style: ZV31Text.body.copyWith(color: ZV31.of(context).ink))],
      ),
    );
  }
}
