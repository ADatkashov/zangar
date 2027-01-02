import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../partners/partners_api.dart';
import 'strings.dart';
import 'dispute_v31.dart' show v31Scope;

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

