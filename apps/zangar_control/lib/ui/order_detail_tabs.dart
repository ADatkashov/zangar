import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import '../partners/partners_api.dart';
import '../specialists/specialist_profile_api.dart';
import 'company_parts.dart' show ratingText;
import 'control_order_map.dart';
import 'localization/orders_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'order_party_links.dart';
import 'order_presentation.dart';
import 'order_v31.dart';
import 'strings.dart';

/// Performer tab (Figma 127:248576): the company and the assigned specialist beside where the specialist is.
class OrderSpecialistTab extends StatefulWidget {
  const OrderSpecialistTab({super.key, required this.order, this.extras, this.masterLocation, this.profiles, this.partners, this.orders});

  /// Finds the company and the specialist behind the two rows; a row that is not found opens nothing.
  final PartnersApi? partners;

  /// Order history of the opened specialist.
  final ControlOrdersApi? orders;

  final ControlOrder order;

  /// Specialist rating; null without it.
  final OrderExtras? extras;
  final Widget? masterLocation;

  /// Gives the city and the completed orders of the specialist; rows without it are left out.
  final SpecialistProfileApi? profiles;

  @override
  State<OrderSpecialistTab> createState() => _OrderSpecialistTabState();
}

class _OrderSpecialistTabState extends State<OrderSpecialistTab> {
  SpecialistProfile? _profile;
  Partner? _company;
  GlobalSpecialist? _person;

  @override
  void initState() {
    super.initState();
    _load();
    _find();
  }

  Future<void> _find() async {
    final api = widget.partners;
    final id = widget.order.specialistId;
    if (api == null || id == null) return;
    try {
      final person = (await api.controlSpecialists()).where((g) => g.id == id).firstOrNull;
      if (person == null) return;
      final company = (await api.partners()).where((p) => p.id == person.partnerId).firstOrNull;
      if (!mounted) return;
      setState(() {
        _person = person;
        _company = company;
      });
    } on Object {
      // without the directory permission the rows stay as the order says them
    }
  }

  Future<void> _load() async {
    final api = widget.profiles;
    final id = widget.order.specialistId;
    if (api == null || id == null) return;
    try {
      final p = await api.profile(id);
      if (mounted) setState(() => _profile = p);
    } on Object {
      // the card then shows what the order itself says
    }
  }

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _tab);

  Widget _tab(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final o = widget.order;
    final rating = widget.extras?.specialistRating;
    final city = _company?.city ?? _profile?.city;
    final company = _company;
    final person = _person;
    final links = OrderPartyLinks.maybeOf(context);
    final people = OrderCard31(
      key: const Key('detail-specialist'),
      title: s['odTabSpecialist'],
      children: [
        OrderTileRow31(
          glyph: ZV31Glyph.store,
          title: o.partnerName,
          subtitle: city == null ? s['odCompany'] : '${s['odCompany']} · $city',
          onTap: company == null || links == null ? null : () => links.company(context, company, widget.partners!),
        ),
        OrderTileRow31(
          glyph: ZV31Glyph.user,
          title: o.specialistName ?? s['noSpecialist'],
          subtitle: person != null && person.linked ? '${s['ordersThSpecialist']} · ${w['spfCanSignIn']}' : s['ordersThSpecialist'],
          onTap: person == null || links == null ? null : () => links.specialist(context, widget.partners!, widget.orders, person),
        ),
        if (rating != null) OrderLine31(w['spfSpecialistRating'], ratingText(s.lang, rating), shortValue: true),
        if (_profile != null) OrderLine31(w['spfCompletedOrders'], '${_profile!.completed}', shortValue: true),
      ],
    );
    final where = OrderCard31(
      key: const Key('detail-where'),
      title: w['spfWhere'],
      children: [
        if (o.hasMapPoint) ControlOrderMap(order: o),
        ?widget.masterLocation,
        if (!o.hasMapPoint && widget.masterLocation == null) Text(w['spfNoPosition'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
      ],
    );
    return OrderTabBody31(
      child: OrderColumns31(startWidth: 420, start: [people], end: [where]),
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
                    kindLabel:
                        s[switch (p.kind) {
                          'before' => 'photoBefore',
                          'after' => 'photoAfter',
                          _ => 'photoEvidence',
                        }],
                    sizeBytes: p.sizeBytes,
                  ),
              ]),
              viewUrl: (photoId) => widget.api.photoViewUrl(orderId, photoId),
              title: '${orderV31Text(context, stage)}${shown.isEmpty ? '' : ' · ${shown.length}'}',
              emptyText: orderV31Text(context, 'noPhotos'),
              errorText: s['photosError'],
              retryLabel: s['retry'],
              viewFailedText: s['photoViewFailed'],
              closeLabel: s['close'],
            ),
          ],
        );
        final before = [
          for (final p in photos)
            if (p.kind == 'before') p,
        ];
        final after = [
          for (final p in photos)
            if (p.kind == 'after') p,
        ];
        final other = [
          for (final p in photos)
            if (p.kind != 'before' && p.kind != 'after') p,
        ];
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

/// Statuses tab (Figma 127:248676): what happened with who did it, then the steps still ahead.
class OrderStatusesTab extends StatelessWidget {
  const OrderStatusesTab({super.key, required this.order, required this.events, required this.failed, required this.onRetry});

  final ControlOrder order;
  final List<AuditEvent>? events;
  final bool failed;
  final VoidCallback onRetry;

  static const _flow = ['assigned', 'accepted', 'en_route', 'arrived', 'in_progress', 'completed'];

  /// The frame lists these steps ahead; arrival and work show once they happen.
  static const _drawnAhead = {'assigned', 'accepted', 'en_route', 'completed'};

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
            Text(
              s['historyFailed'],
              key: const Key('history-failed'),
              style: ZV31Text.body.copyWith(color: z.dangerFg),
            ),
            TextButton(onPressed: onRetry, child: Text(s['retry'])),
          ],
        ),
      );
    }
    if (events == null) {
      return const OrderTabBody31(child: ZSkeleton(key: Key('history-loading'), height: 96));
    }
    // Events that change no status (estimates, notes) belong to the communications tab.
    final changes = [
      for (final e in events)
        if (e.fromStatus != e.toStatus || e.action == 'assign') e,
    ];
    final status = order.status == 'confirmed' ? 'pending' : order.status;
    final open = status == 'pending' || _flow.contains(status) && status != 'completed';
    final ahead = open ? _flow.sublist(_flow.indexOf(status) + 1).where(_drawnAhead.contains) : const <String>[];
    String who(AuditEvent e) => switch (e.actorRole) {
      'pro' => order.specialistName ?? s['role_pro'],
      'business' => orderV31Text(context, 'hist.company'),
      _ => s['role_${e.actorRole}'],
    };
    String step(String status) => _flow.contains(status) ? orderV31Text(context, 'hist.$status') : orderStatusLabel(s, status);
    return OrderTabBody31(
      listKey: const Key('detail-statuses'),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: OrderCard31(
            title: orderV31Text(context, 'history'),
            children: [
              for (final (i, e) in changes.indexed)
                OrderHistoryLine31(
                  key: Key('event-$i'),
                  done: true,
                  current: i == changes.length - 1 && status != 'completed',
                  title: '${e.fromStatus == null && e.toStatus == 'pending' ? s['odCreated'] : step(e.toStatus)} · ${who(e)}',
                  note: (e.detail ?? '').isEmpty ? null : e.detail,
                  time: formatWhen(s.lang, e.at),
                ),
              for (final next in ahead) OrderHistoryLine31(key: Key('ahead-$next'), done: false, current: false, title: step(next)),
            ],
          ),
        ),
      ),
    );
  }
}
