import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'localization/orders_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
import 'strings.dart';

/// Performer tab (Figma 127:248576): the company and the assigned specialist, with the live position while it is shared.
class OrderSpecialistTab extends StatelessWidget {
  const OrderSpecialistTab({super.key, required this.order, this.extras, this.masterLocation});

  final ControlOrder order;

  /// Specialist rating; null without it.
  final OrderExtras? extras;
  final Widget? masterLocation;

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _tab);

  Widget _tab(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final o = order;
    final rating = extras?.specialistRating;
    return OrderTabBody31(
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: OrderCard31(
            key: const Key('detail-specialist'),
            title: s['odTabSpecialist'],
            children: [
              OrderTileRow31(glyph: ZV31Glyph.store, title: o.partnerName, subtitle: s['odCompany']),
              OrderTileRow31(
                glyph: ZV31Glyph.user,
                title: o.specialistName ?? s['noSpecialist'],
                subtitle: s['odAssignedSpec'],
              ),
              if (rating != null)
                OrderTileRow31(
                  glyph: ZV31Glyph.star,
                  title: rating.toStringAsFixed(1),
                  subtitle: w.count('odReviews', extras!.specialistReviews),
                ),
              OrderLine31(s['ordersThStatus'], orderStatusLabel(s, o.status)),
              ?masterLocation,
            ],
          ),
        ),
      ),
    );
  }
}

/// Photos tab (Figma 127:248620): the evidence the specialist uploaded, grouped by stage and viewed through the
/// control API.
class OrderPhotosTab extends StatefulWidget {
  const OrderPhotosTab({super.key, required this.order, required this.api});

  final ControlOrder order;
  final ControlOrdersApi api;

  @override
  State<OrderPhotosTab> createState() => _OrderPhotosTabState();
}

class _OrderPhotosTabState extends State<OrderPhotosTab> {
  late Future<List<ControlPhoto>> _photos = widget.api.photos(widget.order.id);
  int _attempt = 0;

  void _retry() => setState(() {
    _attempt++;
    _photos = widget.api.photos(widget.order.id);
  });

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _tab);

  Widget _tab(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final orderId = widget.order.id;
    return FutureBuilder<List<ControlPhoto>>(
      future: _photos,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const OrderTabBody31(child: ZSkeleton(height: 96));
        }
        final photos = snapshot.data;
        if (photos == null) {
          return OrderTabBody31(
            child: OrderCard31(
              children: [
                Text(s['photosError'], style: ZV31Text.body.copyWith(color: z.dangerFg)),
                TextButton(key: const Key('evidence-retry'), onPressed: _retry, child: Text(s['retry'])),
              ],
            ),
          );
        }
        Widget group(String stage, List<ControlPhoto> shown) => OrderCard31(
          children: [
            EvidencePhotos(
              key: ValueKey('photos-$orderId-$stage-$_attempt'),
              load: () => SynchronousFuture([
                for (final p in shown)
                  EvidencePhoto(
                    id: p.id,
                    kindLabel: s[switch (p.kind) {
                      'before' => 'photoBefore',
                      'after' => 'photoAfter',
                      _ => 'photoEvidence',
                    }],
                    sizeBytes: p.sizeBytes,
                  ),
              ]),
              viewUrl: (photoId) => widget.api.photoViewUrl(orderId, photoId),
              title: '${orderV31Text(context, stage)}${shown.isEmpty ? '' : ' · ${shown.length}'}',
              emptyText: s['photosEmpty'],
              errorText: s['photosError'],
              retryLabel: s['retry'],
              viewFailedText: s['photoViewFailed'],
              closeLabel: s['close'],
            ),
          ],
        );
        final before = [for (final p in photos) if (p.kind == 'before') p];
        final after = [for (final p in photos) if (p.kind == 'after') p];
        final other = [for (final p in photos) if (p.kind != 'before' && p.kind != 'after') p];
        return OrderTabBody31(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [group('before', before), group('after', after), if (other.isNotEmpty) group('other', other)],
          ),
        );
      },
    );
  }
}

/// Statuses tab (Figma 127:248676): the audit trail of the order.
class OrderStatusesTab extends StatelessWidget {
  const OrderStatusesTab({super.key, required this.events, required this.failed, required this.onRetry});

  final List<AuditEvent>? events;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _tab);

  Widget _tab(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final events = this.events;
    if (failed) {
      return OrderTabBody31(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s['historyFailed'], key: const Key('history-failed'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
            TextButton(onPressed: onRetry, child: Text(s['retry'])),
          ],
        ),
      );
    }
    if (events == null) {
      return const OrderTabBody31(child: ZSkeleton(key: Key('history-loading'), height: 96));
    }
    return OrderTabBody31(
      listKey: const Key('detail-statuses'),
      child: OrderCard31(
        title: orderV31Text(context, 'history'),
        children: [
          for (var i = 0; i < events.length; i++)
            OrderHistoryLine31(
              key: Key('event-$i'),
              done: true,
              current: i == events.length - 1,
              title:
                  '${s['act_${events[i].action}'] == 'act_${events[i].action}' ? events[i].action : s['act_${events[i].action}']} · ${orderStatusLabel(s, events[i].toStatus)}',
              note: [
                s['role_${events[i].actorRole}'],
                if ((events[i].detail ?? '').isNotEmpty) events[i].detail!,
              ].join(' · '),
              time: orderWhen31(events[i].at),
            ),
        ],
      ),
    );
  }
}
