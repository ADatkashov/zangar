import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import 'team_v31.dart';

/// One row of the team list (BZ-V3-070): initials, name, specialty with what the specialist does now, then the
/// rating, the Pro link and an outstanding invitation.
class TeamSpecialistCard extends StatelessWidget {
  const TeamSpecialistCard({super.key, required this.person, required this.stats, required this.onTap});
  final Specialist person;
  final SpecialistStats? stats;
  final VoidCallback onTap;

  /// On shift and with known statistics: free or on an order; otherwise the employment and shift status.
  String _state(Strings s) {
    if (!person.active) return s['teamStInactive'];
    if (!person.available) return s['offShift'];
    final known = stats;
    if (known == null) return s['teamStActive'];
    return known.activeOrders > 0 ? s['v2OnOrder'] : s['v2Available'];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final p = person;
    final specialty = p.specialtyFor(s.lang);
    final invite = switch (p.inviteStatus) {
      'pending' => s['invitePending'],
      'expired' => s['inviteExpired'],
      _ => null,
    };
    return InkWell(
      key: Key('specialist-${p.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            TeamAvatar(name: p.name),
            const SizedBox(width: 12),
            Expanded(
              child: DefaultTextStyle.merge(
                style: ZV31Text.caption.copyWith(color: z.inkMuted),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, key: Key('specialist-name-${p.id}'), style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    TeamFacts([if (specialty != null && specialty.isNotEmpty) Text(specialty), Text(_state(s))]),
                    TeamFacts([
                      if (stats?.ratingAvg != null)
                        Text('★ ${ratingText(s.lang, stats!.ratingAvg!)} (${stats!.publishedReviews})', key: Key('specialist-rating-${p.id}')),
                      Text(p.linked ? s['teamInPro'] : s['teamNotConnected'], key: Key('specialist-link-${p.id}')),
                    ]),
                    if (invite != null)
                      Text(invite, key: Key('specialist-invite-${p.id}'), style: ZV31Text.captionStrong.copyWith(color: z.warningFg)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
          ],
        ),
      ),
    );
  }
}
