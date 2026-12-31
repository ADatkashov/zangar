import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../partners/partners_api.dart';
import 'localization/people_loc.dart';
import 'people_table.dart';
import 'people_v31.dart';
import 'strings.dart';

String companyInitials(Partner p) {
  final name = p.name.trim();
  if (name.isEmpty) return '?';
  final parts = name.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return (parts.first.substring(0, 1) +
          (parts.length > 1 ? parts[1].substring(0, 1) : ''))
      .toUpperCase();
}

(PTone, String) _status(Strings s, Partner p) =>
    p.servicesCount > 0 ? (PTone.success, s['bizStActive']) : (PTone.neutral, s['bizStEmpty']);

/// Phone/narrow list of companies. The badge is derived from the services count (the contract has no partner status).
class CompanyCards extends StatelessWidget {
  const CompanyCards({super.key, required this.items, required this.onOpen, this.header = const []});
  final List<Partner> items;
  final void Function(Partner) onOpen;

  /// Scrolls with the list.
  final List<Widget> header;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return ListView(
      key: const Key('companies-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        ...header,
        for (final p in items) ...[
          Builder(
            builder: (context) {
              final (tone, label) = _status(s, p);
              return PCard(
                key: Key('company-${p.id}'),
                padding: EdgeInsets.zero,
                clip: true,
                child: InkWell(
                  onTap: () => onOpen(p),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                        ),
                        Text(
                          [
                            if ((p.city ?? '').isNotEmpty) p.city!,
                            '${s['bizThOrders']}: ${p.ordersCount}',
                            '${s['bizThServices']}: ${p.servicesCount}',
                          ].join(' · '),
                          style: muted,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        PTag(tone: tone, label: label),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
        ],
        Text('${s['ordersShown']}: ${items.length}', key: const Key('companies-shown'), style: muted),
      ],
    );
  }
}

/// Wide table of companies (desktop).
class CompanyTable extends StatelessWidget {
  const CompanyTable({
    super.key,
    required this.items,
    required this.onOpen,
    this.selected,
    this.header = const [],
    this.padding = const EdgeInsets.all(ZSpace.md),
  });
  final List<Partner> items;
  final void Function(Partner) onOpen;
  final String? selected;
  final List<Widget> header;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return ListView(
      key: const Key('companies-table'),
      padding: padding,
      children: [
        ...header,
        PTable(
          columns: [
            pFlex(s['bizThCompany'], 3),
            pFlex(s['bizThCity'], 2),
            pFixed(s['bizThServices'], 90),
            pFixed(s['bizThOrders'], 90),
            pFixed(s['bizThSpecialists'], 120),
            pFixed(s['bizThCreated'], 130),
          ],
          rows: [
            for (final p in items)
              (
                key: Key('company-${p.id}'),
                onTap: () => onOpen(p),
                selected: p.id == selected,
                cells: [
                  PTitleCell(
                    title: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.body),
                    caption: (p.tradeName ?? '').isNotEmpty && p.tradeName != p.name ? p.tradeName : null,
                  ),
                  Text(p.city ?? '—'),
                  Text('${p.servicesCount}'),
                  Text('${p.ordersCount}'),
                  Text('${p.specialistsCount}'),
                  Text(shortDate(s.lang, p.createdAt)),
                ],
                narrow: PNarrowRow(title: Text(p.name), lines: [p.city ?? '—']),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('companies-shown'),
            style: ZV31Text.caption.copyWith(color: z.inkMuted),
          ),
        ),
      ],
    );
  }
}

/// Companies / specialists / applications switch of the Business section.
class BusinessSegments extends StatelessWidget {
  const BusinessSegments({
    super.key,
    required this.segment,
    required this.showApplications,
    required this.onChanged,
  });

  /// 0 companies, 1 applications, 2 specialists.
  final int segment;
  final bool showApplications;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = PeopleStrings.of(context);
    Widget chip(String key, String label, int value) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: PChip(key: Key(key), label: label, selected: segment == value, onTap: () => onChanged(value)),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          chip('biz-seg-companies', p['segCompanies'], 0),
          chip('biz-seg-specialists', p['segSpecialists'], 2),
          if (showApplications) chip('biz-seg-applications', p['segApplications'], 1),
        ],
      ),
    );
  }
}
