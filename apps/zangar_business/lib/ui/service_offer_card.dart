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
    required this.busy,
    required this.busyHere,
    required this.onOpen,
  });
  final OfferService offer;

  final bool busy;
  final bool busyHere;
  final VoidCallback onOpen;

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
              if (!roomy) price,
            ]),
          ),
          if (roomy) ...[const SizedBox(width: 8), price],
          if (busyHere)
            const Padding(padding: EdgeInsets.all(14), child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))
          else
            Padding(padding: const EdgeInsets.only(left: 8), child: ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted)),
        ]),
      ),
    );
  }

}
