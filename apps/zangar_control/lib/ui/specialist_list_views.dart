import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../partners/partners_api.dart';
import 'strings.dart';
import 'control_palette.dart';

const _violet = controlViolet;

String specialistInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((x) => x.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  return (parts.first.substring(0, 1) +
          (parts.length > 1 ? parts[1].substring(0, 1) : ''))
      .toUpperCase();
}

/// Round initials avatar. Decorative: the name next to it carries the meaning, and the contract has no photo.
class SpecialistAvatar extends StatelessWidget {
  const SpecialistAvatar({super.key, required this.name, this.radius = 21});
  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: radius,
      backgroundColor: _violet.withValues(alpha: 0.14),
      child: Text(
        specialistInitials(name),
        style: TextStyle(
          fontSize: radius * 0.66,
          fontWeight: FontWeight.w700,
          color: _violet,
        ),
      ),
    ),
  );
}

/// Link / verification / restriction badges shared by the list, the table and the profile hero.
class SpecialistBadges extends StatelessWidget {
  const SpecialistBadges({
    super.key,
    required this.person,
    this.showLink = true,
  });
  final GlobalSpecialist person;
  final bool showLink;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Wrap(
      spacing: ZSpace.xs,
      runSpacing: ZSpace.xs,
      children: [
        if (showLink)
          ZStatusBadge(
            kind: person.linked ? ZStatusKind.confirmed : ZStatusKind.neutral,
            label: person.linked ? s['spLinkedYes'] : s['spLinkedNo'],
          ),
        ZStatusBadge(
          kind: person.verified ? ZStatusKind.success : ZStatusKind.neutral,
          label: person.verified ? s['spVerifiedYes'] : s['spVerifiedNo'],
        ),
        if (person.restricted)
          ZStatusBadge(kind: ZStatusKind.danger, label: s['spRestrictedYes']),
      ],
    );
  }
}

/// Three counters (total / linked / unverified). On phones they share one row at equal width instead of scrolling
/// sideways (the third counter used to be off-screen); wide screens keep the 220 dp cards.
class SpecialistKpiRow extends StatelessWidget {
  const SpecialistKpiRow({super.key, required this.all, required this.compact});
  final List<GlobalSpecialist> all;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final tiles = [
      (
        'kpi-sp-total',
        s['spTotal'],
        '${all.length}',
        Icons.badge_outlined,
        _violet,
      ),
      (
        'kpi-sp-linked',
        s['spLinked'],
        '${all.where((g) => g.linked).length}',
        Icons.link,
        controlGreen,
      ),
      (
        'kpi-sp-unverified',
        s['spUnverified'],
        '${all.where((g) => !g.verified).length}',
        Icons.fact_check_outlined,
        controlAmber,
      ),
    ];
    if (compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: ZSpace.sm),
                Expanded(child: _KpiTile(tile: tiles[i], compact: true)),
              ],
            ],
          ),
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
      child: Row(
        children: [
          for (final tile in tiles)
            Padding(
              padding: const EdgeInsets.only(right: ZSpace.md),
              child: SizedBox(
                width: 220,
                child: _KpiTile(tile: tile, compact: false),
              ),
            ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({required this.tile, required this.compact});
  final (String, String, String, IconData, Color) tile;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (key, label, value, icon, tint) = tile;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final badge = Container(
      width: compact ? 32 : 42,
      height: compact ? 32 : 42,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(compact ? 10 : 12),
      ),
      child: Icon(icon, size: compact ? 18 : 21, color: tint),
    );
    final texts = [
      Text(
        label,
        style: t.bodySmall?.copyWith(color: z.muted),
        maxLines: compact ? 2 : 1,
        overflow: TextOverflow.ellipsis,
      ),
      Text(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
    ];
    return Semantics(
      container: true,
      label: '$label: $value',
      excludeSemantics: true,
      child: ZCard(
        key: Key(key),
        child: compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  badge,
                  const SizedBox(height: ZSpace.xs),
                  texts[1],
                  texts[0],
                ],
              )
            : Row(
                children: [
                  badge,
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: texts,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Phone list: one card per specialist.
class SpecialistCards extends StatelessWidget {
  const SpecialistCards({super.key, required this.items, required this.onOpen});
  final List<GlobalSpecialist> items;
  final void Function(GlobalSpecialist person) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('sp-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final g = items[i];
        final spec = g.specialty(s.lang);
        return ZCard(
          key: Key('specialist-${g.id}'),
          onTap: () => onOpen(g),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SpecialistAvatar(name: g.name),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.name,
                          style: t.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          [
                            g.partnerName,
                            if (spec != null && spec.isNotEmpty) spec,
                          ].join(' · '),
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  ExcludeSemantics(
                    child: Icon(Icons.chevron_right, color: z.muted),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Align(
                alignment: Alignment.centerRight,
                child: SpecialistBadges(person: g),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Desktop table: specialist + phone, company, specialisation, link, verification / restriction, created date.
class SpecialistTable extends StatelessWidget {
  const SpecialistTable({super.key, required this.items, required this.onOpen});
  final List<GlobalSpecialist> items;
  final void Function(GlobalSpecialist person) onOpen;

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
    Widget cell(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium,
      ),
    );
    return ListView(
      key: const Key('sp-table'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: ZSpace.sm,
          ),
          child: Row(
            children: [
              head(s['spThSpecialist'], 26),
              head(s['spThCompany'], 18),
              head(s['spThSpecialty'], 16),
              head(s['spThLink'], 14),
              head(s['spThVerified'], 16),
              head(s['spThCreated'], 14),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final g in items)
          InkWell(
            key: Key('specialist-${g.id}'),
            onTap: () => onOpen(g),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.sm,
                vertical: 10,
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 26,
                    child: Row(
                      children: [
                        SpecialistAvatar(name: g.name, radius: 17),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                g.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                              if ((g.phone ?? '').isNotEmpty)
                                Text(
                                  g.phone!,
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
                  cell(g.partnerName, 18),
                  cell(g.specialty(s.lang) ?? '—', 16),
                  Expanded(
                    flex: 14,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: g.linked
                            ? ZStatusKind.confirmed
                            : ZStatusKind.neutral,
                        label: g.linked ? s['spLinkedYes'] : s['spLinkedNo'],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SpecialistBadges(person: g, showLink: false),
                    ),
                  ),
                  cell(
                    g.createdAt == null
                        ? '—'
                        : formatWhen(s.lang, g.createdAt!),
                    14,
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
      ],
    );
  }
}
