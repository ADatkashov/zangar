import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'order_parts.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Specialist tab: who is assigned and for which company.
class OrderSpecialistTab extends StatelessWidget {
  const OrderSpecialistTab({super.key, required this.order});

  final ControlOrder order;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = order;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        ZCard(
          key: const Key('detail-specialist'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OrderSectionTitle(Icons.person_outline, s['odAssignedSpec']),
              const SizedBox(height: ZSpace.md),
              Row(
                children: [
                  OrderInitialAvatar(
                    name: o.specialistName,
                    radius: 30,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.specialistName ?? s['noSpecialist'],
                          style: t.titleMedium,
                        ),
                        Text(
                          '${s['odCompany']}: ${o.partnerName}',
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                '${s['odTabStatuses']}: ${orderStatusLabel(s, o.status)}',
                style: t.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Photos tab: the evidence the specialist uploaded, loaded and viewed through the control API.
class OrderPhotosTab extends StatelessWidget {
  const OrderPhotosTab({super.key, required this.order, required this.api});

  final ControlOrder order;
  final ControlOrdersApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = order;
    String kind(String k) =>
        s[switch (k) {
          'before' => 'photoBefore',
          'after' => 'photoAfter',
          _ => 'photoEvidence',
        }];
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        EvidencePhotos(
          key: ValueKey('photos-${o.id}'),
          load: () async => [
            for (final p in await api.photos(o.id))
              EvidencePhoto(
                id: p.id,
                kindLabel: kind(p.kind),
                sizeBytes: p.sizeBytes,
              ),
          ],
          viewUrl: (photoId) => api.photoViewUrl(o.id, photoId),
          title: s['photosTitle'],
          emptyText: s['photosEmpty'],
          errorText: s['photosError'],
          retryLabel: s['retry'],
          viewFailedText: s['photoViewFailed'],
          closeLabel: s['close'],
        ),
      ],
    );
  }
}

/// Statuses tab: the audit trail of the order.
class OrderStatusesTab extends StatelessWidget {
  const OrderStatusesTab({
    super.key,
    required this.events,
    required this.failed,
    required this.onRetry,
  });

  final List<AuditEvent>? events;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final events = this.events;
    if (failed) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(
            s['historyFailed'],
            key: const Key('history-failed'),
            style: t.bodyMedium?.copyWith(color: z.danger),
          ),
          TextButton(onPressed: onRetry, child: Text(s['retry'])),
        ],
      );
    }
    if (events == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: const [ZSkeleton(key: Key('history-loading'), height: 96)],
      );
    }
    return ListView(
      key: const Key('detail-statuses'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        for (var i = 0; i < events.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              key: Key('event-$i'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s['act_${events[i].action}'] == 'act_${events[i].action}' ? events[i].action : s['act_${events[i].action}']} · ${orderStatusLabel(s, events[i].toStatus)}',
                    style: t.titleSmall,
                  ),
                  Text(
                    '${s['role_${events[i].actorRole}']} · ${orderTimestamp(s, events[i].at)}',
                    style: t.bodySmall?.copyWith(color: z.muted),
                  ),
                  if ((events[i].detail ?? '').isNotEmpty)
                    Text(events[i].detail!),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
