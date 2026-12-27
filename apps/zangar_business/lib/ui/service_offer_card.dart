import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart' show serviceGlyph;
import 'biz_colors.dart';
import 'price_format.dart';
import 'strings.dart';

class ServiceOfferCard extends StatelessWidget {
  const ServiceOfferCard({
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
    required this.onRestore,
  });
  final OfferService offer;

  /// All-time order count from `GET /partner/services/{id}/stats`; null result = unknown.
  final Future<int?>? orders;
  final bool busy;
  final bool busyHere;
  final VoidCallback onOpen;
  /// False for roles without OFFERS_WRITE: the card is read-only (no menu).
  final bool canWrite;
  final VoidCallback onEdit;
  final VoidCallback onChangeVisibility;
  final VoidCallback onArchive;
  final VoidCallback onRestore;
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
                color: BizColors.shadow,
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
                    FutureBuilder<int?>(
                      future: orders,
                      builder: (context, count) => Text(
                        '${orderCountText(s.lang, count.data)}  •  ${s['svcFrom']} ${formatPrice(offer.priceFrom)}',
                        key: Key('service-orders-${offer.id}'),
                        style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ZSpace.xs),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _statusPill(s, offer, colors),
                  if (!canWrite)
                    const SizedBox.shrink()
                  else if (busyHere)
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
                      onSelected: (v) => switch (v) {
                        'edit' => onEdit(),
                        'archive' => onArchive(),
                        'restore' => onRestore(),
                        _ => onChangeVisibility(),
                      },
                      itemBuilder: (_) => offer.archived
                          ? [
                              PopupMenuItem(
                                key: Key('service-restore-${offer.id}'),
                                value: 'restore',
                                child: Text(s['svcRestore']),
                              ),
                            ]
                          : [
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
                              PopupMenuItem(
                                key: Key('service-archive-${offer.id}'),
                                value: 'archive',
                                child: Text(
                                  s['svcArchive'],
                                  style: TextStyle(color: colors.danger),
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
    // Lifecycle first: archived, then moderation, then the catalog switch.
    final (label, fg, bg) = offer.archived
        ? (s['svcStatusArchived'], colors.muted, colors.skeleton)
        : offer.awaitsModeration
        ? (s['svcStatusModeration'], const Color(0xFF8A5A00), const Color(0xFFFFF1D6))
        : offer.rejected
        ? (s['svcStatusRejected'], colors.danger, colors.danger.withValues(alpha: .12))
        : offer.active
        ? (s['svcStatusActive'], const Color(0xFF1B8A4B), const Color(0xFFE3F5EA))
        : (s['svcStatusInactive'], colors.muted, colors.skeleton);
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
            label,
            key: Key('service-pill-${offer.id}'),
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
        serviceGlyph(offer.title),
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
