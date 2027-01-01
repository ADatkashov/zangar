import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../beauty/invite.dart';
import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../ui/reviews_screen.dart' show ReviewsScreen;
import '../ui/strings.dart';
import 'app_settings.dart';
import 'profile_app_settings_screen.dart';
import 'profile_company_screen.dart';
import 'profile_header.dart';
import 'profile_help_screen.dart';
import 'profile_my_data_screen.dart';
import 'profile_security_screens.dart';
import 'profile_specialization_screen.dart';
import 'profile_widgets.dart';

/// Profile tab (127:203883): the specialist's server profile (name, company, rating), then data, company,
/// specialization, reviews, settings, security and help; nothing below. Language, theme, notifications, about and
/// sign-out are under «Настройки», disputes and support under «Помощь и поддержка». Shows no tokens and no personal
/// data beyond the server profile.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.settings,
    required this.onSignOut,
    required this.api,
  });
  final AppSettings settings;
  final VoidCallback onSignOut;
  final JobsApi api;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  ProMe? _me;

  @override
  void initState() {
    super.initState();
    _loadMe();
  }

  Future<void> _loadMe() async {
    try {
      final me = await widget.api.me();
      if (mounted) setState(() => _me = me);
    } catch (_) {
      // honest fallback: the band shows the generic account title until the profile loads
    }
  }

  void _push(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final me = _me;
    return RealtimeRefresh(
      topics: const {
        RealtimeTopics.order,
        RealtimeTopics.availability,
        RealtimeTopics.review,
        RealtimeTopics.membership,
      },
      onRefresh: _loadMe,
      child: _body(s, t, me),
    );
  }

  Widget _body(Strings s, TextTheme t, ProMe? me) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) => ListView(
        key: const Key('profile'),
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
        children: [
          ProfileHeaderBand(
            me: me,
            onOpenData: () => _push(ProfileMyDataScreen(api: widget.api)),
          ),
          ..._account(s, me),
        ],
      ),
    );
  }

  /// The rows of frame 127:203883, in its order.
  List<Widget> _account(Strings s, ProMe? me) => [
    ProfileMenuRow(
      key: const Key('profile-data'),
      icon: Icons.person_outline,
      label: s['myData'],
      onTap: () => _push(ProfileMyDataScreen(api: widget.api)),
    ),
    ProfileMenuRow(
      key: const Key('profile-company'),
      icon: Icons.apartment_outlined,
      label: s['companyRow'],
      subtitle: me?.partnerName,
      onTap: () => _push(ProfileCompanyScreen(api: widget.api)),
    ),
    ProfileMenuRow(
      key: const Key('profile-spec'),
      icon: Icons.build_outlined,
      label: s['specialization'],
      subtitle: me?.specialtyFor(s.lang),
      onTap: () => _push(ProfileSpecializationScreen(api: widget.api)),
    ),
    ProfileMenuRow(
      key: const Key('profile-reviews'),
      icon: Icons.star_outline,
      label: s['reviewsRow'],
      onTap: () => _push(ReviewsScreen(api: widget.api)),
    ),
    ProfileMenuRow(
      key: const Key('profile-app-settings'),
      icon: Icons.settings_outlined,
      label: s['settings'],
      subtitle: s['settingsRowSubtitle'],
      // The invitation scope sits under the navigator, so the pushed screen cannot look it up itself.
      onTap: () => _push(
        ProfileAppSettingsScreen(
          settings: widget.settings,
          api: widget.api,
          onSignOut: widget.onSignOut,
          invite: BeautyInviteScope.offered(context),
        ),
      ),
    ),
    ProfileMenuRow(
      key: const Key('profile-security'),
      icon: Icons.lock_outline,
      label: s['securityScreenTitle'],
      onTap: () => _push(const ProfileSecurityScreen()),
    ),
    ProfileMenuRow(
      key: const Key('profile-help'),
      icon: Icons.help_outline,
      label: s['helpTitle'],
      onTap: () => _push(ProfileHelpScreen(api: widget.api)),
    ),
  ];
}
