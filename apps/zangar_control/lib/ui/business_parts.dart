import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../partners/partners_api.dart';
import 'strings.dart';
import 'control_palette.dart';

String companyInitials(Partner p) {
  final name = p.name.trim();
  if (name.isEmpty) return '?';
  final parts = name.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return (parts.first.substring(0, 1) +
          (parts.length > 1 ? parts[1].substring(0, 1) : ''))
      .toUpperCase();
}

/// Phone/narrow list of companies. The badge is derived from the services count (the contract has no partner status).
class CompanyCards extends StatelessWidget {
  const CompanyCards({super.key, required this.items, required this.onOpen});
  final List<Partner> items;
  final void Function(Partner) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('companies-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        if (i == items.length) {
          return Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('companies-shown'),
            style: t.bodySmall,
          );
        }
        final p = items[i];
        final active = p.servicesCount > 0;
        return ZCard(
          key: Key('company-${p.id}'),
          onTap: () => onOpen(p),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 21,
                    backgroundColor: controlViolet
                        .withValues(alpha: 0.14),
                    child: Text(
                      companyInitials(p),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: controlViolet,
                      ),
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: t.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          [
                            if ((p.city ?? '').isNotEmpty) p.city!,
                            '${s['bizThOrders']}: ${p.ordersCount}',
                            '${s['bizThServices']}: ${p.servicesCount}',
                          ].join(' · '),
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: ZSpace.xs),
                        ZStatusBadge(
                          kind: active
                              ? ZStatusKind.success
                              : ZStatusKind.neutral,
                          label: active ? s['bizStActive'] : s['bizStEmpty'],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Wide table of companies (desktop).
class CompanyTable extends StatelessWidget {
  const CompanyTable({super.key, required this.items, required this.onOpen});
  final List<Partner> items;
  final void Function(Partner) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    Widget cell(String text, int flex, {FontWeight? weight}) => Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight),
      ),
    );
    return ListView(
      key: const Key('companies-table'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: ZSpace.sm,
          ),
          child: Row(
            children: [
              head(s['bizThCompany'], 30),
              head(s['bizThCity'], 16),
              head(s['bizThServices'], 14),
              head(s['bizThOrders'], 14),
              head(s['bizThSpecialists'], 16),
              head(s['bizThCreated'], 18),
              head(s['bizThStatus'], 18),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final p in items)
          InkWell(
            key: Key('company-${p.id}'),
            onTap: () => onOpen(p),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.sm,
                vertical: 10,
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 30,
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: controlViolet
                              .withValues(alpha: 0.14),
                          child: Text(
                            companyInitials(p),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: controlViolet,
                            ),
                          ),
                        ),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                              if ((p.tradeName ?? '').isNotEmpty)
                                Text(
                                  p.tradeName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  cell(p.city ?? '—', 16),
                  cell('${p.servicesCount}', 14, weight: FontWeight.w600),
                  cell('${p.ordersCount}', 14, weight: FontWeight.w600),
                  cell('${p.specialistsCount}', 16),
                  cell(
                    p.createdAt == null
                        ? '—'
                        : formatWhen(s.lang, p.createdAt!),
                    18,
                  ),
                  Expanded(
                    flex: 18,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: p.servicesCount > 0
                            ? ZStatusKind.success
                            : ZStatusKind.neutral,
                        label: p.servicesCount > 0
                            ? s['bizStActive']
                            : s['bizStEmpty'],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('companies-shown'),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// Companies / applications switch of the Business section.
class BusinessSegments extends StatelessWidget {
  const BusinessSegments({
    super.key,
    required this.segment,
    required this.companiesCount,
    required this.showApplications,
    required this.onChanged,
  });
  final int segment;
  final int companiesCount;
  final bool showApplications;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return SizedBox(
      height: 54,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: ZSpace.md,
          vertical: ZSpace.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: ZSpace.xs),
              child: ChoiceChip(
                key: const Key('biz-seg-companies'),
                label: Text('${s['bizCompanies']} ($companiesCount)'),
                selected: segment == 0,
                onSelected: (_) => onChanged(0),
              ),
            ),
            if (showApplications)
              ChoiceChip(
                key: const Key('biz-seg-applications'),
                label: Text(s['applicationTitle']),
                selected: segment == 1,
                onSelected: (_) => onChanged(1),
              ),
          ],
        ),
      ),
    );
  }
}
