import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_models.dart';
import '../paged_view.dart';
import 'trust_event_filters.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

/// Security events with the server's filters, sort and pagination.
class TrustEventsView extends StatefulWidget {
  const TrustEventsView({super.key, required this.api, required this.cityName});
  final TrustApi api;
  final String Function(String slug) cityName;

  @override
  State<TrustEventsView> createState() => _TrustEventsViewState();
}

class _TrustEventsViewState extends State<TrustEventsView> {
  EventFilter _filter = const EventFilter();
  int _applied = 0;

  /// Only cities that have events can be chosen: the API has no directory of city ids.
  late final Future<TrustSummary?> _summary = widget.api.summary(90).then<TrustSummary?>((v) => v, onError: (_) => null);

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FutureBuilder<TrustSummary?>(
          future: _summary,
          builder: (context, snapshot) => EventFilters(
            cities: {
              for (final c in snapshot.data?.byCity ?? const <CityCount>[])
                if (c.cityId != null && c.city != null) c.cityId!: widget.cityName(c.city!),
            },
            onApply: (filter) => setState(() {
              _filter = filter;
              _applied++;
            }),
          ),
        ),
        Expanded(
          child: PagedView<SecurityEvent>(
            key: ValueKey(_applied),
            fetch: (offset, limit) => widget.api.events(_filter, limit: limit, offset: offset),
            emptyText: s['noEvents'],
            forbidden: trustForbidden(s),
            itemBuilder: (context, e) => _EventCard(event: e, cityName: widget.cityName),
          ),
        ),
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.cityName});
  final SecurityEvent event;
  final String Function(String slug) cityName;

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final t = Theme.of(context).textTheme;
    final e = event;
    final lines = <(String, String?)>[
      (s['actorShort'], [s[e.actorRole], ?e.actorSubject].join(' · ')),
      (s['action'], e.action),
      (s['resource'], e.resourceType == null ? null : [e.resourceType!, ?e.resourceId].join(' · ')),
      (s['city'], e.city == null ? null : cityName(e.city!)),
      (s['reasonCode'], e.reasonCode),
      (s['correlation'], e.correlationId),
    ];
    return ZCard(
      key: Key('trust-event-${e.id}'),
      child: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(s[e.type], style: t.titleSmall),
                TrustBadges([severityBadge(s, e.severity), statusBadge(s, e.result)]),
              ],
            ),
            Text(trustWhen(s, e.occurredAt), style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
            Wrap(
              spacing: ZSpace.md,
              children: [
                for (final (label, value) in lines)
                  if (value != null)
                    SizedBox(width: box.maxWidth >= 700 ? (box.maxWidth - ZSpace.md) / 2 : box.maxWidth, child: TrustLine(label, value)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
