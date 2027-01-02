import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../clients/client_directory_api.dart';
import '../amount_format.dart';
import '../city_label.dart';
import '../localization/admin_strings.dart';
import '../localization/people_loc.dart';
import '../order_presentation.dart' show orderStatusLabel;
import '../paged_view.dart';
import '../people_table.dart';
import '../people_v31.dart';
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

String _day(AdminStrings s, DateTime t) => shortDate(s.lang, t);

/// The address table drops the year of the current year, as the frame does.
String _lastUsed(AdminStrings s, DateTime t) => t.toLocal().year == DateTime.now().year ? formatWhen(s.lang, t.toLocal()).split(',').first : _day(s, t);

/// The order cell of the frames: "№", the number, and the service after a dot.
class _Order extends StatelessWidget {
  const _Order(this.number, [this.service]);
  final String number;
  final String? service;

  @override
  Widget build(BuildContext context) => Wrap(children: [const Text('№'), Text(number), if (service != null) Text(' · $service')]);
}

PTone _orderTone(String status) => switch (status) {
  'completed' => PTone.success,
  'declined' || 'cancelled' => PTone.neutral,
  _ => PTone.warning,
};

/// A server-paged V3.1 table; [row] builds one record.
class _ClientTable<T> extends StatelessWidget {
  const _ClientTable({
    required this.fetch,
    required this.emptyText,
    required this.columns,
    required this.row,
    this.topics = const {},
    this.forbidden,
    this.note,
  });
  final PageFetch<T> fetch;
  final String emptyText;
  final List<PColumn> columns;
  final PRow Function(T item) row;
  final Set<String> topics;
  final (String, String)? forbidden;
  final String? note;

  @override
  Widget build(BuildContext context) => PagedView<T>(
    topics: topics,
    fetch: fetch,
    emptyText: emptyText,
    forbidden: forbidden,
    header: note == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(note!, style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted)),
          ),
    itemBuilder: (_, _) => const SizedBox.shrink(), // the table is built as one body
    bodyBuilder: (context, items) => PTable(columns: columns, rows: [for (final item in items) row(item)]),
  );
}

/// 011: order history.
class ClientOrdersTab extends StatelessWidget {
  const ClientOrdersTab({super.key, required this.api, required this.subject, this.cities = const {}});
  final ClientDirectoryApi api;
  final String subject;

  /// City slug to name.
  final Map<String, String> cities;

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    return _ClientTable<ClientOrder>(
      topics: LiveTopics.orders,
      fetch: (offset, limit) => api.orders(subject, limit: limit, offset: offset),
      emptyText: a['cdEmptyOrders'],
      columns: [pFlex(p['colOrder'], 4), pFlex(p['colCompany'], 2), pFixed(p['colVisit'], 160), pFixed(p['colSum'], 120), pFixed(p['colStatus'], 160)],
      row: (o) {
        final title = _Order(o.orderNumber, o.serviceTitle);
        final visit = _when(a, o.slotStart);
        final city = (o.city ?? '').isEmpty ? null : cityLabel(cities, o.city!);
        final price = clientOrderPrice(s, o);
        final tag = PTag(tone: _orderTone(o.status), label: orderStatusLabel(s, o.status));
        return (
          key: Key('client-order-${o.id}'),
          onTap: null,
          selected: false,
          cells: [
            PTitleCell(title: title, caption: city),
            Text(o.partnerName),
            Text(visit),
            Text(price),
            tag,
          ],
          narrow: PNarrowRow(title: title, lines: [?city, o.partnerName, '${a['cdVisit']}: $visit · $price'], trailing: tag),
        );
      },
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
    final p = PeopleStrings.of(context);
    return _ClientTable<ClientAddress>(
      fetch: (offset, limit) => api.addresses(subject, limit: limit, offset: offset),
      emptyText: a['cdEmptyAddresses'],
      forbidden: (a['cdNoAddrPerm'], a['cdNoAddrPermBody']),
      note: p['addrNote'],
      columns: [
        pFlex(p['colAddress']),
        pFixed(p['colApt'], 90),
        pFixed(p['colEntrance'], 114),
        pFixed(p['colFloor'], 90),
        pFixed(p['colOrders'], 110),
        pFixed(p['colLastUsed'], 175),
      ],
      row: (x) {
        final last = _lastUsed(a, x.lastUsedAt);
        return (
          key: Key('client-address-${x.street}-${x.apartment}'),
          onTap: null,
          selected: false,
          cells: [Text(x.street), Text(x.apartment), Text(x.entrance ?? '—'), Text(x.floor ?? '—'), Text('${x.orders}'), Text(last)],
          narrow: PNarrowRow(
            title: Text('${x.street}, ${a['cdApt']} ${x.apartment}'),
            lines: [
              if (x.entrance != null || x.floor != null)
                [if (x.entrance != null) '${a['cdEntrance']} ${x.entrance}', if (x.floor != null) '${a['cdFloor']} ${x.floor}'].join(', '),
              '${a['cdUsed']}: ${x.orders} · ${a['cdLastUsed']}: $last',
            ],
          ),
        );
      },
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
    final p = PeopleStrings.of(context);
    return _ClientTable<ClientReview>(
      topics: LiveTopics.reviews,
      fetch: (offset, limit) => api.reviews(subject, limit: limit, offset: offset),
      emptyText: a['cdEmptyReviews'],
      columns: [pFlex(p['colOrder'], 2), pFixed(p['colRating'], 100), pFlex(p['colComment'], 3), pFixed(p['colStatus'], 170)],
      row: (r) {
        final title = _Order(r.orderNumber, (r.partnerName ?? '').isEmpty ? null : r.partnerName);
        final date = _day(a, r.createdAt);
        final comment = r.comment == null || r.comment!.isEmpty ? '—' : r.comment!;
        final tag = PTag(tone: r.published ? PTone.success : PTone.neutral, label: r.published ? a['cdVisible'] : a['cdHidden']);
        final rating = Text('${r.rating}', semanticsLabel: '${r.rating} / 5');
        return (
          key: Key('client-review-${r.id}'),
          onTap: null,
          selected: false,
          cells: [
            PTitleCell(title: title, caption: date),
            rating,
            Text(comment),
            tag,
          ],
          narrow: PNarrowRow(title: title, lines: ['${p['colRating']}: ${r.rating} · $date', comment], trailing: tag),
        );
      },
    );
  }
}

/// 013: disputes opened by the client.
class ClientDisputesTab extends StatelessWidget {
  const ClientDisputesTab({super.key, required this.api, required this.subject});
  final ClientDirectoryApi api;
  final String subject;

  PTone _tone(String st) => switch (st) {
    'open' => PTone.warning,
    'resolved' => PTone.success,
    _ => PTone.neutral,
  };

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    final p = PeopleStrings.of(context);
    String label(String st) => switch (st) {
      'open' => a['cdDsOpen'],
      'resolved' => a['cdDsResolved'],
      'rejected' => a['cdDsRejected'],
      _ => st,
    };
    return _ClientTable<ClientDispute>(
      topics: LiveTopics.disputes,
      fetch: (offset, limit) => api.disputes(subject, limit: limit, offset: offset),
      emptyText: a['cdEmptyDisputes'],
      columns: [pFlex(p['colDispute'], 2), pFlex(p['colReason'], 2), pFixed(p['colOpened'], 160), pFixed(p['colStatus'], 160)],
      row: (d) {
        final title = _Order(d.orderNumber);
        final closed = d.resolvedAt == null ? null : '${a['cdResolvedAt']}: ${_day(a, d.resolvedAt!)}';
        final opened = _day(a, d.createdAt);
        final tag = PTag(tone: _tone(d.status), label: label(d.status));
        return (
          key: Key('client-dispute-${d.id}'),
          onTap: null,
          selected: false,
          cells: [
            PTitleCell(title: title, caption: closed),
            Text(d.reason),
            Text(opened),
            tag,
          ],
          narrow: PNarrowRow(title: title, lines: [d.reason, opened, ?closed], trailing: tag),
        );
      },
    );
  }
}
