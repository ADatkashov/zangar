import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import '../ui/plural.dart';
import '../ui/pro_v31.dart';
import '../ui/strings.dart';

String _initials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .take(2)
    .map((w) => w[0].toUpperCase())
    .join();

/// V3.1 profile header (frame 127:203883): initials, name, specialty and company, then the verification and rating tags.
/// There is no photo API, so the avatar carries initials.
class ProfileHeaderBand extends StatelessWidget {
  const ProfileHeaderBand({super.key, required this.me, required this.onOpenData});

  final ProMe? me;
  final VoidCallback onOpenData;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final me = this.me;
    final subtitle = me == null
        ? s['signedInBody']
        : [?me.specialtyFor(s.lang), me.partnerName].where((v) => v.isNotEmpty).join(' · ');
    return ProV31(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: me == null ? null : onOpenData,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: ZSpace.sm),
              child: Row(
                children: [
                  ExcludeSemantics(child: ZV31Avatar(initials: me == null ? '' : _initials(me.name), size: 40)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(me?.name ?? s['account'], key: const Key('account'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                        Text(subtitle, style: ZV31Text.captionStrong.copyWith(color: z.muted)),
                      ],
                    ),
                  ),
                  if (me != null)
                    IconButton(
                      key: const Key('profile-header-open'),
                      tooltip: s['myData'],
                      onPressed: onOpenData,
                      icon: Icon(Icons.chevron_right, color: z.muted),
                    ),
                ],
              ),
            ),
          ),
          // Holds the tags' room while the profile loads, so a restored scroll position is not clamped.
          if (me == null)
            const SizedBox(height: 76)
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(20, ZSpace.xs, 20, ZSpace.sm),
              child: Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.sm,
                children: [
                  ProfileVerifiedPill(me: me),
                  if (me.ratingAvg case final rating?) _rating(s, rating, me.publishedReviews),
                  ZV31StatusTag(
                    '${me.completedJobs} ${_lowerFirst(s['completedJobsLabel'])}',
                    showIcon: false,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _rating(Strings s, double rating, int reviews) {
    final value = rating.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',');
    return Semantics(
      label: s['a11yRating'].replaceAll('{n}', value),
      excludeSemantics: true,
      child: _Rating('$value · ${s.plural('reviewsCount', reviews)}'),
    );
  }

  static String _lowerFirst(String value) => value.isEmpty ? value : value[0].toLowerCase() + value.substring(1);
}

/// The neutral tag with a star: the text font has no «★» glyph, so the star is an icon.
class _Rating extends StatelessWidget {
  const _Rating(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: z.skeleton, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star, size: 14, color: z.ink),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: ZV31Text.captionStrong.copyWith(color: z.ink))),
        ],
      ),
    );
  }
}

/// Verified / not verified tag; empty until the profile loads.
class ProfileVerifiedPill extends StatelessWidget {
  const ProfileVerifiedPill({super.key, required this.me});

  final ProMe? me;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final me = this.me;
    if (me == null) return const SizedBox.shrink();
    return ZV31StatusTag(
      s[me.verified ? 'verifiedTag' : 'notVerified'],
      key: const Key('profile-verified-pill'),
      tone: me.verified ? ZV31Tone.success : ZV31Tone.neutral,
    );
  }
}
