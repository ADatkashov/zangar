import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'specialist_status_pill.dart';
import 'strings.dart';

/// One row of the team list (ref 47): initials, name with specialty and rating, then the status and Pro link on the right.
/// When the longest word of the name would not fit beside them, they move under the name so it is never cut.
class TeamSpecialistCard extends StatelessWidget {
  const TeamSpecialistCard({super.key, required this.person, required this.stats, required this.onTap});
  final Specialist person;
  final SpecialistStats? stats;
  final VoidCallback onTap;

  static const _avatar = 68.0, _chevron = 24.0, _sideMax = 128.0;

  double _width(BuildContext context, String text, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final theme = Theme.of(context);
    final p = person;
    final nameStyle = theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    final initials = p.name.trim().isEmpty
        ? '?'
        : p.name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.substring(0, 1).toUpperCase()).join();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('specialist-${p.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: z.card,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: BizColors.shadow, blurRadius: 16, offset: Offset(0, 4))],
          ),
          padding: const EdgeInsets.all(ZSpace.md),
          child: LayoutBuilder(
            builder: (context, box) {
              final longest = p.name.split(RegExp(r'\s+')).map((w) => _width(context, w, nameStyle)).fold(0.0, math.max);
              // The side column is as wide as its Pro line (icon + gap + label), capped.
              final link = _width(context, p.linked ? s['teamInPro'] : s['teamNotConnected'], theme.textTheme.bodySmall);
              final side = math.min(_sideMax, math.max(96.0, link + 22));
              final stacked = longest > box.maxWidth - _avatar - ZSpace.md - ZSpace.sm - side - _chevron;
              return Row(
                children: [
                  Container(
                    width: _avatar,
                    height: _avatar,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: BizColors.brandAvatar, borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      initials,
                      style: TextStyle(color: z.primary, fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ..._identity(context, s, nameStyle),
                        if (stacked) ...[const SizedBox(height: 6), ..._status(context, s)],
                      ],
                    ),
                  ),
                  if (!stacked) ...[
                    const SizedBox(width: ZSpace.sm),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: _sideMax),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: _status(context, s)),
                    ),
                  ],
                  Icon(Icons.chevron_right_rounded, color: z.primary),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _identity(BuildContext context, Strings s, TextStyle? nameStyle) {
    final theme = Theme.of(context);
    final p = person;
    final specialty = p.specialtyFor(s.lang);
    return [
      Text(p.name, key: Key('specialist-name-${p.id}'), maxLines: 3, overflow: TextOverflow.ellipsis, style: nameStyle),
      if (specialty != null && specialty.isNotEmpty)
        Text(specialty, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
      if (stats?.ratingAvg != null)
        Row(
          children: [
            const Icon(Icons.star_rounded, size: 18, color: BizColors.star),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '${stats!.ratingAvg!.toStringAsFixed(1)} (${stats!.publishedReviews})',
                key: Key('specialist-rating-${p.id}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
    ];
  }

  List<Widget> _status(BuildContext context, Strings s) {
    final z = ZangarColors.of(context);
    final theme = Theme.of(context);
    final p = person;
    final invite = switch (p.inviteStatus) {
      'pending' => (s['invitePending'], BizColors.warningText),
      'expired' => (s['inviteExpired'], z.danger),
      _ => null,
    };
    return [
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SpecialistStatusPill(person: p),
        ),
      ),
      const SizedBox(height: 6),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(p.linked ? Icons.smartphone : Icons.phonelink_erase, size: 18, color: p.linked ? z.ink : z.muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              p.linked ? s['teamInPro'] : s['teamNotConnected'],
              key: Key('specialist-link-${p.id}'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: p.linked ? z.ink : z.muted),
            ),
          ),
        ],
      ),
      if (invite != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            invite.$1,
            key: Key('specialist-invite-${p.id}'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: invite.$2),
          ),
        ),
    ];
  }
}
