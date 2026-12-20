import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'price_format.dart';
import 'strings.dart';

class ServiceOfferCard extends StatelessWidget {
  const ServiceOfferCard({
    super.key,
    required this.offer,
    required this.busy,
    required this.busyHere,
    required this.onOpen,
    required this.onEdit,
    required this.onChangeVisibility,
  });
  final OfferService offer;
  final bool busy;
  final bool busyHere;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onChangeVisibility;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);

    final text = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);

    return Material(
      key: Key('service-${offer.id}'),
      color: colors.card,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: busy ? null : onOpen,
        child: Ink(
          decoration: BoxDecoration(
            color: ZangarColors.of(context).card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.outline.withValues(alpha: .6)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x142A0C8C),
                blurRadius: 12,
                offset: Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(ZSpace.sm + 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _thumb(offer, colors),
              const SizedBox(width: ZSpace.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      offer.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${s['svcFrom']} ${formatPrice(offer.priceFrom)}',
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${offer.masterName} · ${offer.workStart}–${offer.workEnd}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ZSpace.xs),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _statusPill(s, offer, colors),
                  if (busyHere)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    PopupMenuButton<String>(
                      key: Key('service-menu-${offer.id}'),
                      tooltip: s['svcMenu'],
                      enabled: !busy,
                      icon: Icon(Icons.more_horiz, color: colors.muted),
                      onSelected: (v) =>
                          v == 'edit' ? onEdit() : onChangeVisibility(),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          key: Key('service-edit-${offer.id}'),
                          value: 'edit',
                          child: Text(s['svcEdit']),
                        ),
                        PopupMenuItem(
                          key: Key('service-visibility-${offer.id}'),
                          value: 'visibility',
                          child: Text(
                            offer.active
                                ? s['svcDeactivate']
                                : s['svcActivate'],
                            style: offer.active
                                ? TextStyle(color: colors.danger)
                                : null,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusPill(Strings s, OfferService offer, ZangarColors colors) {
    final fg = offer.active ? const Color(0xFF1B8A4B) : colors.muted;
    final bg = offer.active ? const Color(0xFFE3F5EA) : colors.skeleton;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(
            offer.active ? s['svcStatusActive'] : s['svcStatusInactive'],
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _thumb(OfferService offer, ZangarColors colors) {
    const size = 72.0;
    final radius = BorderRadius.circular(14);
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: radius,
      ),
      child: Icon(
        Icons.home_repair_service_outlined,
        color: colors.primary,
        size: 32,
      ),
    );
    if (offer.imageUrl == null) return fallback;
    return ClipRRect(
      borderRadius: radius,
      child: Image.network(
        offer.imageUrl!,
        key: Key('service-cover-${offer.id}'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
