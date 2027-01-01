import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../partners/partners_api.dart';
import 'strings.dart';
import 'control_palette.dart';
import 'dispute_v31.dart' show v31Scope;
import 'v2_list.dart';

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
  Widget build(BuildContext context) => v31Scope(
    (context) => ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: ZV31.of(context).primarySoft,
        child: Text(
          specialistInitials(name),
          style: TextStyle(fontSize: radius * 0.66, fontWeight: FontWeight.w700, color: ZV31.of(context).onPrimarySoft),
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

/// The list of Control Design V2: initials, name, direction with company and rating, one status at the right.
class SpecialistCards extends StatelessWidget {
  const SpecialistCards({super.key, required this.items, required this.onOpen, required this.footer});
  final List<GlobalSpecialist> items;

  /// The last line of the list.
  final Widget footer;
  final void Function(GlobalSpecialist person) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    (ZStatusKind, String) status(GlobalSpecialist g) => g.restricted
        ? (ZStatusKind.danger, s['spRestrictedYes'])
        : !g.verified
        ? (ZStatusKind.neutral, s['spVerifiedNo'])
        : g.available
        ? (ZStatusKind.success, s['spAvailable'])
        : (ZStatusKind.neutral, s['spOffShift']);
    return ListView.separated(
      key: const Key('sp-list'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.md),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox.shrink(), // the rows carry their own gap
      itemBuilder: (context, i) {
        if (i == items.length) return footer;
        final g = items[i];
        final (kind, label) = status(g);
        return V2Row(
          key: Key('specialist-${g.id}'),
          onTap: () => onOpen(g),
          leading: SpecialistAvatar(name: g.name),
          title: g.name,
          subtitle: [
            s['directionHome'],
            g.partnerName,
            if (g.rating != null) '${s['spRating']} ${g.rating!.toStringAsFixed(1)}',
          ].join(' · '),
          trailing: ZStatusBadge(kind: kind, label: label),
        );
      },
    );
  }
}
