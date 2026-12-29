import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/app_settings.dart';
import '../shell/profile_security_screens.dart';
import 'kit.dart';
import 'reviews_screen.dart';
import 'schedule_screen.dart';
import 'settings_screen.dart';
import 'strings.dart';
import 'v2.dart';
import 'workspaces.dart';

typedef _Profile = ({ProProfile me, List<SalonReview> reviews});

/// Who the specialist is and the way to income, reviews, hours, security and settings.
class BeautyProfileTab extends StatelessWidget {
  const BeautyProfileTab({
    super.key,
    required this.beauty,
    required this.settings,
    required this.onSignOut,
    required this.openIncome,
  });
  final BeautyWorkspace beauty;
  final AppSettings settings;
  final VoidCallback onSignOut;
  final VoidCallback openIncome;

  Future<_Profile> _load() async {
    final (me, reviews) = await (beauty.api.me(), beauty.api.reviews()).wait;
    return (me: me, reviews: reviews);
  }

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) =>
      BeautyLoad<_Profile>(load: _load, changes: beauty.changes, builder: (context, data, _) => _body(context, data));

  Widget _body(BuildContext context, _Profile data) {
    final s = BeautyStrings.of(context);
    return BeautyList(
      children: [
        _Header(
          me: data.me,
          published: [
            for (final r in data.reviews)
              if (r.published) r,
          ],
        ),
        BeautySection(s['manage']),
        BeautyItem(
          key: const Key('beauty-finances'),
          icon: Icons.account_balance_wallet_outlined,
          title: s['finances'],
          subtitle: s['financesHint'],
          onTap: openIncome,
        ),
        BeautyItem(
          key: const Key('beauty-reviews'),
          icon: Icons.star_outline,
          title: s['reviews'],
          subtitle: s['reviewsHint'],
          onTap: () => _push(context, BeautyReviewsScreen(beauty: beauty)),
        ),
        BeautyItem(
          key: const Key('beauty-schedule'),
          icon: Icons.schedule,
          title: s['mySchedule'],
          subtitle: data.me.partnerName,
          onTap: () => _push(context, BeautyScheduleScreen(beauty: beauty, partnerId: data.me.partnerId)),
        ),
        BeautyItem(
          key: const Key('beauty-security'),
          icon: Icons.shield_outlined,
          title: s['security'],
          subtitle: s['securityHint'],
          onTap: () => _push(context, const ProfileSecurityScreen()),
        ),
        BeautyItem(
          key: const Key('beauty-settings'),
          icon: Icons.settings_outlined,
          title: s['settingsTitle'],
          subtitle: s['settingsHint'],
          onTap: () => _push(context, BeautySettingsScreen(beauty: beauty, settings: settings, onSignOut: onSignOut)),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.me, required this.published});
  final ProProfile me;
  final List<SalonReview> published;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    final muted = TextStyle(fontSize: 12, color: z.muted);
    return BeautyCard(
      child: Row(
        children: [
          BeautyAvatar(me.name, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  me.name,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: z.ink),
                ),
                Text('${me.city} · ${me.partnerName}', style: muted),
                Text(
                  published.isEmpty
                      ? s['noRating']
                      : '★ ${average(s.lang, published)} · ${s.plural('reviews', published.length)}',
                  style: muted,
                ),
              ],
            ),
          ),
          if (me.verified) ...[const SizedBox(width: 8), BeautyChip(s['verified'], z.success)],
        ],
      ),
    );
  }
}
