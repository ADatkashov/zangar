import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import '../ui/pro_chrome.dart';
import '../ui/strings.dart';
import 'profile_widgets.dart';

/// Emerald identity band (ref 66): centered title, avatar, name, specialty, rating pill.
class ProfileHeaderBand extends StatelessWidget {
  const ProfileHeaderBand({
    super.key,
    required this.me,
    required this.onOpenData,
  });

  final ProMe? me;
  final VoidCallback onOpenData;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final me = this.me;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ProPalette.emeraldMid, ProPalette.emerald, ProPalette.emeraldDeep],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.sm + 4, // breathing room under the band edge (DEV frame 2026-12-23: title was flush)
            ZSpace.md,
            ZSpace.md - 6, // the header height stays the same
          ),
          child: Column(
            children: [
              Semantics(
                header: true,
                child: Text(
                  s['tabProfile'],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  // No licensed photo exists (no photo API, no fake people): a neutral silhouette in the ring of the mock.
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? ProPalette.tileDark
                          : ProPalette.tileMint,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: ClipOval(child: const ProAvatarSilhouette()),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          me?.name ?? s['account'],
                          key: const Key('account'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 1.25,
                          ),
                        ),
                        Text(
                          me?.specialtyFor(s.lang) ??
                              me?.partnerName ??
                              s['signedInBody'],
                          // DEV frame 2026-12-23: one line cut the company name off.
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: ZSpace.xs),
                        Wrap(
                          spacing: ZSpace.sm,
                          runSpacing: ZSpace.xs,
                          children: [
                            if (me != null && me.ratingAvg != null)
                              Semantics(
                                label: s['a11yRating'].replaceAll(
                                  '{n}',
                                  me.ratingAvg!
                                      .toStringAsFixed(1)
                                      .replaceAll(
                                        '.',
                                        s.lang == 'en' ? '.' : ',',
                                      ),
                                ),
                                excludeSemantics: true,
                                child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star,
                                      size: 13,
                                      color: ProPalette.amber,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        me.ratingAvg!
                                            .toStringAsFixed(1)
                                            .replaceAll(
                                              '.',
                                              s.lang == 'en' ? '.' : ',',
                                            ),
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: ProPalette.emerald,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ),
                            if (me != null)
                              Text(
                                '${me.completedJobs} ${profileLowerFirst(s['completedJobsLabel'])}',
                                style: t.bodySmall?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                          ],
                        ),
                        if (me != null) ...[
                          const SizedBox(height: ZSpace.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: ProPalette.emeraldMint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    me.available
                                        ? s['activeStatus']
                                        : s['takeBreak'],
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (me != null)
                    IconButton(
                      key: const Key('profile-header-open'),
                      tooltip: s['myData'],
                      onPressed: onOpenData,
                      icon: const Icon(
                        Icons.chevron_right,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Verified / not verified pill shown on the verification row; empty until the profile loads.
class ProfileVerifiedPill extends StatelessWidget {
  const ProfileVerifiedPill({super.key, required this.me});

  final ProMe? me;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final me = this.me;
    if (me == null) return const SizedBox.shrink();
    final verified = me.verified;
    return Container(
      key: const Key('profile-verified-pill'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: verified
            ? const Color(0xFFD9FBE7)
            : ZangarColors.of(context).skeleton,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The mock's verified pill is text only; the info glyph marks the pending state.
          if (!verified) ...[
            Icon(
              Icons.info_outline,
              size: 13,
              color: ZangarColors.of(context).muted,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              verified ? s['verifiedYes'] : s['notVerified'],
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: verified
                    ? const Color(0xFF067647)
                    : ZangarColors.of(context).muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
