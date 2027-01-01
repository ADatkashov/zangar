import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'price_format.dart';
import 'service_v31.dart';
import 'strings.dart';

/// Lifecycle first: archived, then moderation, then the catalog switch.
String serviceRowStatus(Strings s, OfferService offer) => s[offer.archived
    ? 'svcRowArchived'
    : offer.awaitsModeration
    ? 'svcRowModeration'
    : offer.rejected
    ? 'svcRowRejected'
    : offer.active
    ? 'svcRowPublished'
    : 'svcRowHidden'];

/// One offer of the services list: cover, title, duration and status, price.
class ServiceOfferRow extends StatelessWidget {
  const ServiceOfferRow({
    super.key,
    required this.offer,
    this.orders,
    required this.busy,
    required this.busyHere,
    required this.onOpen,
    this.canWrite = true,
    required this.onEdit,
    required this.onChangeVisibility,
    required this.onArchive,
  });
  final OfferService offer;

  /// All-time order count from `GET /partner/services/{id}/stats`; null result = unknown.
  final Future<int?>? orders;
  final bool busy;
  final bool busyHere;
  final VoidCallback onOpen;

  /// False for roles without OFFERS_WRITE: the row is read-only (no menu).
  final bool canWrite;
  final VoidCallback onEdit;
  final VoidCallback onChangeVisibility;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    // The price moves under the text when the screen or the text size leaves no room beside it.
    final roomy = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) >= 340;
    final price = Text('${s['svcFrom']} ${formatPrice(offer.priceFrom)}', style: ZV31Text.bodyStrong.copyWith(color: z.ink));
    return InkWell(
      key: Key('service-${offer.id}'),
      onTap: busy ? null : onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          ServiceThumb(title: offer.title, url: offer.imageUrl, imageKey: Key('service-cover-${offer.id}')),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(offer.title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
              const SizedBox(height: 2),
              Wrap(children: [
                if (!offer.archived && offer.slotMinutes > 0) Text('${offer.slotMinutes} ${s['svcMinutes']} · ', style: muted),
                Text(serviceRowStatus(s, offer), key: Key('service-pill-${offer.id}'), style: muted),
              ]),
              // Not on the frame; the all-time order count of the list is kept on its own line.
              if (!offer.archived)
                FutureBuilder<int?>(
                  future: orders,
                  builder: (context, count) => Text(orderCountText(s.lang, count.data), key: Key('service-orders-${offer.id}'), style: muted),
                ),
              if (!roomy) price,
            ]),
          ),
          if (roomy) ...[const SizedBox(width: 8), price],
          if (busyHere)
            const Padding(padding: EdgeInsets.all(14), child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))
          else if (canWrite && !offer.archived)
            _menu(s, z)
          else
            Padding(padding: const EdgeInsets.only(left: 8), child: ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted)),
        ]),
      ),
    );
  }

  Widget _menu(Strings s, ZV31 z) => SizedBox(
    width: 32,
    height: 48,
    child: PopupMenuButton<String>(
    key: Key('service-menu-${offer.id}'),
    tooltip: s['svcMenu'],
    enabled: !busy,
    padding: EdgeInsets.zero,
    icon: Icon(Icons.more_vert, color: z.inkMuted, size: 20),
    onSelected: (v) => switch (v) {
      'edit' => onEdit(),
      'archive' => onArchive(),
      _ => onChangeVisibility(),
    },
    itemBuilder: (_) => [
      PopupMenuItem(key: Key('service-edit-${offer.id}'), value: 'edit', child: Text(s['svcEdit'])),
      PopupMenuItem(
        key: Key('service-visibility-${offer.id}'),
        value: 'visibility',
        child: Text(offer.active ? s['svcDeactivate'] : s['svcActivate'], style: offer.active ? TextStyle(color: z.dangerFg) : null),
      ),
      PopupMenuItem(key: Key('service-archive-${offer.id}'), value: 'archive', child: Text(s['svcArchive'], style: TextStyle(color: z.dangerFg))),
    ],
  ),
  );
}
