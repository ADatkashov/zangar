import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../clients/client_directory_api.dart';
import '../amount_format.dart';
import '../localization/admin_strings.dart';
import '../order_presentation.dart' show orderStatusKind, orderStatusLabel;
import '../paged_view.dart';
import '../strings.dart';
import '../../realtime/live.dart';

String _when(AdminStrings s, DateTime t) => formatWhen(s.lang, t.toLocal());

String clientOrderPrice(Strings s, ClientOrder o) {
  final amount = o.priceFrom;
  if (amount == null) return '—';
  final symbol = currencySymbol(o.currency);
  final grouped = groupAmount(amount);
  return switch (o.priceType) {
    'fixed' => '$grouped $symbol',
    'from' => '${s['priceFromPrefix']} $grouped $symbol',
    _ => '—',
  };
}

Widget _row(BuildContext context, {Key? key, required List<Widget> children}) => ZCard(
  key: key,
  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
);

TextStyle? _muted(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted);

/// 011: order history.
class ClientOrdersTab extends StatelessWidget {
  const ClientOrdersTab({super.key, required this.api, required this.subject});
  final ClientDirectoryApi api;
  final String subject;

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    final s = Strings.of(context);
    return PagedView<ClientOrder>(
      topics: LiveTopics.orders,
      fetch: (offset, limit) => api.orders(subject, limit: limit, offset: offset),
      emptyText: a['cdEmptyOrders'],
      itemBuilder: (context, o) => _row(
        context,
        key: Key('client-order-${o.id}'),
        children: [
          Row(
            children: [
              Expanded(child: Text(o.orderNumber, style: Theme.of(context).textTheme.titleSmall)),
              ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
            ],
          ),
          Text('${o.serviceTitle} · ${o.partnerName}'),
          Text('${a['cdVisit']}: ${_when(a, o.slotStart)} · ${clientOrderPrice(s, o)}', style: _muted(context)),
        ],
      ),
    );
  }
}

/// 012: delivery addresses used in orders; personal data -> 403 shows a "no permission" state.
class ClientAddressesTab extends StatelessWidget {
  const ClientAddressesTab({super.key, required this.api, required this.subject});
  final ClientDirectoryApi api;
  final String subject;

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    return PagedView<ClientAddress>(
      fetch: (offset, limit) => api.addresses(subject, limit: limit, offset: offset),
      emptyText: a['cdEmptyAddresses'],
      forbidden: (a['cdNoAddrPerm'], a['cdNoAddrPermBody']),
      itemBuilder: (context, x) => _row(
        context,
        key: Key('client-address-${x.street}-${x.apartment}'),
        children: [
          Text('${x.street}, ${a['cdApt']} ${x.apartment}', style: Theme.of(context).textTheme.titleSmall),
          if (x.entrance != null || x.floor != null)
            Text(
              [
                if (x.entrance != null) '${a['cdEntrance']} ${x.entrance}',
                if (x.floor != null) '${a['cdFloor']} ${x.floor}',
              ].join(', '),
            ),
          Text('${a['cdUsed']}: ${x.orders} · ${a['cdLastUsed']}: ${_when(a, x.lastUsedAt)}', style: _muted(context)),
        ],
      ),
    );
  }
}

/// 013: reviews written by the client.
class ClientReviewsTab extends StatelessWidget {
  const ClientReviewsTab({super.key, required this.api, required this.subject});
  final ClientDirectoryApi api;
  final String subject;

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    return PagedView<ClientReview>(
      topics: LiveTopics.reviews,
      fetch: (offset, limit) => api.reviews(subject, limit: limit, offset: offset),
      emptyText: a['cdEmptyReviews'],
      itemBuilder: (context, r) => _row(
        context,
        key: Key('client-review-${r.id}'),
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: '${r.rating} / 5',
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        for (var i = 1; i <= 5; i++)
                          Icon(i <= r.rating ? Icons.star : Icons.star_border, size: 18, color: const Color(0xFFF5A524)),
                        const SizedBox(width: 8),
                        Text(r.orderNumber, style: Theme.of(context).textTheme.titleSmall),
                      ],
                    ),
                  ),
                ),
              ),
              ZStatusBadge(
                kind: r.published ? ZStatusKind.success : ZStatusKind.neutral,
                label: r.published ? a['cdVisible'] : a['cdHidden'],
              ),
            ],
          ),
          if (r.comment != null && r.comment!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(r.comment!)),
          Text(_when(a, r.createdAt), style: _muted(context)),
        ],
      ),
    );
  }
}

/// 013: disputes opened by the client.
class ClientDisputesTab extends StatelessWidget {
  const ClientDisputesTab({super.key, required this.api, required this.subject});
  final ClientDirectoryApi api;
  final String subject;

  ZStatusKind _kind(String st) => switch (st) {
    'open' => ZStatusKind.pending,
    'resolved' => ZStatusKind.success,
    'rejected' => ZStatusKind.declined,
    _ => ZStatusKind.neutral,
  };

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    String label(String st) => switch (st) {
      'open' => a['cdDsOpen'],
      'resolved' => a['cdDsResolved'],
      'rejected' => a['cdDsRejected'],
      _ => st,
    };
    return PagedView<ClientDispute>(
      topics: LiveTopics.disputes,
      fetch: (offset, limit) => api.disputes(subject, limit: limit, offset: offset),
      emptyText: a['cdEmptyDisputes'],
      itemBuilder: (context, d) => _row(
        context,
        key: Key('client-dispute-${d.id}'),
        children: [
          Row(
            children: [
              Expanded(child: Text(d.orderNumber, style: Theme.of(context).textTheme.titleSmall)),
              ZStatusBadge(kind: _kind(d.status), label: label(d.status)),
            ],
          ),
          Text(d.reason),
          Text(
            '${_when(a, d.createdAt)}${d.resolvedAt == null ? '' : ' · ${a['cdResolvedAt']}: ${_when(a, d.resolvedAt!)}'}',
            style: _muted(context),
          ),
        ],
      ),
    );
  }
}
