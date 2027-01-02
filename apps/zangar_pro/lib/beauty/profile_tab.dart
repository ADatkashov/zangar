import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/app_settings.dart';
import '../shell/profile_security_screens.dart';
import 'invite.dart';
import 'kit.dart';
import 'reviews_screen.dart';
import 'schedule_screen.dart';
import 'settings_screen.dart';
import 'strings.dart';
import 'v31.dart';
import 'workspaces.dart';

typedef _Profile = ({ProProfile me, List<SalonReview> reviews});

/// «Профиль» (Figma V3.1 `127:204283`): who the specialist is, then hours, reviews, income, settings, security and the
/// salon code, as flat rows.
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
    final (me, reviews) = await beautyBoth(beauty.api.me(), beauty.api.reviews());
    return (me: me, reviews: reviews);
  }

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) => BeautyV31(
    child: BeautyLoad<_Profile>(load: _load, changes: beauty.changes, builder: (context, data, _) => _body(context, data)),
  );

  Widget _body(BuildContext context, _Profile data) {
    final s = BeautyStrings.of(context);
    final invite = context.getInheritedWidgetOfExactType<BeautyInviteScope>();
    final me = data.me;
    final published = [
      for (final r in data.reviews)
        if (r.published) r,
    ];
    return BeautyList(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        // The frame draws a chevron here, but Beauty has no «my data» screen to open.
        ZV31ListRow(
          key: const Key('beauty-me'),
          icon: ZV31Glyph.user,
          title: me.name,
          subtitle: [me.partnerName, if (me.verified) s['verified']].join(' · '),
        ),
        ZV31ListRow(
          key: const Key('beauty-schedule'),
          icon: ZV31Glyph.calendar,
          title: s['mySchedule'],
          onTap: () => _push(context, BeautyScheduleScreen(beauty: beauty, partnerId: me.partnerId)),
        ),
        ZV31ListRow(
          key: const Key('beauty-reviews'),
          icon: ZV31Glyph.star,
          title: s['reviews'],
          subtitle: published.isEmpty
              ? s['noRating']
              : '★ ${average(s.lang, published)} · ${s.plural('reviews', published.length)}',
          onTap: () => _push(context, BeautyReviewsScreen(beauty: beauty)),
        ),
        ZV31ListRow(
          key: const Key('beauty-finances'),
          icon: ZV31Glyph.money,
          title: s['finances'],
          subtitle: s['financesHint'],
          onTap: openIncome,
        ),
        ZV31ListRow(
          key: const Key('beauty-settings'),
          icon: ZV31Glyph.settings,
          title: s['settingsTitle'],
          subtitle: s['settingsHint'],
          onTap: () => _push(context, BeautySettingsScreen(beauty: beauty, settings: settings, onSignOut: onSignOut)),
        ),
        ZV31ListRow(
          key: const Key('beauty-security'),
          icon: ZV31Glyph.shield,
          title: s['security'],
          subtitle: s['securityHint'],
          onTap: () => _push(context, const ProfileSecurityScreen()),
        ),
        // The server answers what the code may join.
        if (invite != null)
          ZV31ListRow(
            key: const Key('beauty-profile-invite'),
            icon: ZV31Glyph.link,
            title: s['inviteConnect'],
            onTap: () => invite.open(context),
          ),
      ],
    );
  }
}
