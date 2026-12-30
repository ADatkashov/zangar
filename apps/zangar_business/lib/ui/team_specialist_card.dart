import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'specialist_presentation.dart';
import 'specialist_status_pill.dart';
import 'biz_kit.dart';
import 'strings.dart';

/// One row of the team list (ref 47): initials, name with specialty and rating, then the status and Pro link on the right.
/// Design V2 specialist row: initials, name, specialty with rating, the Pro link and whether they are on an order.
class TeamSpecialistCard extends StatelessWidget {
  const TeamSpecialistCard({super.key, required this.person, required this.stats, required this.onTap});
  final Specialist person;
  final SpecialistStats? stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final p = person;
    final specialty = p.specialtyFor(s.lang);
    final muted = t.bodySmall?.copyWith(color: z.muted);
    final invite = switch (p.inviteStatus) {
      'pending' => (s['invitePending'], BizColors.warningText),
      'expired' => (s['inviteExpired'], z.danger),
      _ => null,
    };
    // The availability pill ends the row as in Design V2; under the text when there is no room.
    final roomy = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) >= 340;
    return BizCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        key: Key('specialist-${p.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: scheme.primaryContainer,
              child: MediaQuery.withNoTextScaling(
                child: Text(specialistInitials(p.name), style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, key: Key('specialist-name-${p.id}'), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                if (specialty != null && specialty.isNotEmpty) Text(specialty, style: muted),
                if (stats?.ratingAvg != null)
                  Text('★ ${ratingText(s.lang, stats!.ratingAvg!)} (${stats!.publishedReviews})',
                      key: Key('specialist-rating-${p.id}'), style: muted),
                Text(p.linked ? s['teamInPro'] : s['teamNotConnected'], key: Key('specialist-link-${p.id}'), style: muted),
                if (invite != null)
                  Text(invite.$1, key: Key('specialist-invite-${p.id}'), style: t.bodySmall?.copyWith(color: invite.$2)),
                if (!roomy) ...[const SizedBox(height: ZSpace.xs), _availability(context, s)],
              ]),
            ),
            if (roomy) ...[const SizedBox(width: ZSpace.sm), _availability(context, s)],
          ]),
        ),
      ),
    );
  }

  /// A specialist on shift is free or on an order when the stats are known; otherwise the employment and shift status.
  Widget _availability(BuildContext context, Strings s) {
    final z = ZangarColors.of(context);
    final known = stats;
    if (!person.active || !person.available || known == null) return SpecialistStatusPill(person: person);
    final busy = known.activeOrders > 0;
    return BizChip(busy ? s['v2OnOrder'] : s['v2Available'], busy ? z.pending : z.success);
  }
}
