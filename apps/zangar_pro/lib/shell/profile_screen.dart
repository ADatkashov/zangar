import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../beauty/invite.dart';
import '../beauty/strings.dart' show BeautyStrings;
import '../config.dart';
import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../ui/disputes_screen.dart';
import '../ui/notifications_screen.dart';
import '../ui/reviews_screen.dart' show ReviewsScreen;
import '../ui/plural.dart';
import '../ui/strings.dart';
import '../ui/support_screen.dart';
import '../ui/work_schedule_screen.dart';
import 'app_settings.dart';
import 'profile_app_settings_screen.dart';
import 'profile_company_screen.dart';
import 'profile_header.dart';
import 'profile_help_screen.dart';
import 'profile_my_data_screen.dart';
import 'profile_security_screens.dart';
import 'profile_sheets.dart';
import 'profile_specialization_screen.dart';
import 'profile_widgets.dart';
import '../ui/pro_palette.dart';

/// Profile tab: the specialist's server profile (name, company, rating), own reviews/disputes/support,
/// company and personal data (read-only: the company owns the specialist record), theme/language,
/// security, help and sign-out. Shows no tokens and no personal data beyond the server profile.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.settings,
    required this.onSignOut,
    required this.api,
    this.onOpenSchedule,
  });
  final AppSettings settings;
  final VoidCallback onSignOut;
  final JobsApi api;

  /// Switches the shell to the Schedule tab (the «Мой график» row); null hides the row action.
  /// Switches to the schedule tab in the given mode (the work-schedule screen's «Календарь»).
  final ValueChanged<String>? onOpenSchedule;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  ProMe? _me;
  int? _todayJobs;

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
    try {
      final jobs = await widget.api.list();
      if (!mounted) return;
      final now = CityTime.now();
      final count = jobs
          .where(
            (j) =>
                j.slot.year == now.year &&
                j.slot.month == now.month &&
                j.slot.day == now.day,
          )
          .length;
      setState(() => _todayJobs = count);
    } catch (_) {
      // informational only; the schedule row hides its value
    }
  }

  String _todayJobsLabel(Strings s) => s.plural('todayJobs', _todayJobs ?? 0);

  Future<void> _openWorkSchedule() async {
    final me = _me;
    // Without the profile there is nothing to show yet: the schedule tab has the error and retry states.
    if (me == null) return widget.onOpenSchedule?.call('day');
    final mode = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => WorkScheduleScreen(
          api: widget.api,
          me: me,
          days: null,
          loadDays: true,
          onMeChanged: (updated) {
            if (mounted) setState(() => _me = updated);
          },
        ),
      ),
    );
    if (mode != null && mounted) widget.onOpenSchedule?.call(mode);
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProNotificationsScreen(
          load: widget.api.notifications,
          markRead: widget.api.markNotificationsRead,
          api: widget.api,
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    if (await confirmProfileSignOut(context)) widget.onSignOut();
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
      builder: (context, _) => Column(
        children: [
          ProfileHeaderBand(
            me: me,
            onOpenData: () => _push(ProfileMyDataScreen(api: widget.api)),
          ),
          Expanded(
            child: ListView(
              key: const Key('profile'),
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                ProfileMenuCard(
                  children: [
                    ProfileMenuRow(
                      key: const Key('profile-data'),
                      icon: Icons.person_outline,
                      label: s['myData'],
                      onTap: () => _push(ProfileMyDataScreen(api: widget.api)),
                    ),
                    ProfileMenuRow(
                      key: const Key('profile-spec'),
                      icon: Icons.work_outline,
                      label: s['specializationsPlural'],
                      subtitle: me?.specialtyFor(s.lang),
                      onTap: () =>
                          _push(ProfileSpecializationScreen(api: widget.api)),
                    ),
                    ProfileMenuRow(
                      key: const Key('profile-verification'),
                      icon: Icons.verified_user_outlined,
                      label: s['verificationTitle'],
                      pill: ProfileVerifiedPill(me: me),
                      onTap: () => _push(const ProfileSecurityScreen()),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.md),
                ProfileMenuCard(
                  children: [
                    ProfileMenuRow(
                      key: const Key('profile-schedule'),
                      icon: Icons.calendar_month_outlined,
                      label: s['myScheduleRow'],
                      value: _todayJobs == null ? null : _todayJobsLabel(s),
                      onTap: _openWorkSchedule,
                    ),
                    ProfileMenuRow(
                      key: const Key('profile-notifications'),
                      icon: Icons.notifications_outlined,
                      label: s['notificationsTitle'],
                      onTap: _openNotifications,
                    ),
                    if (PushSettingsScreen.available())
                      ProfileMenuRow(
                        key: const Key('profile-notification-settings'),
                        icon: Icons.tune,
                        label: pushSettingsTitle(s.lang),
                        onTap: () => _push(
                          PushSettingsScreen(
                            service: PushService.active!,
                            languageCode: s.lang,
                          ),
                        ),
                      ),
                    ProfileMenuRow(
                      key: const Key('profile-language'),
                      icon: Icons.language_rounded,
                      label: s['language'],
                      value: switch (s.lang) {
                        'kk' => 'Қазақша',
                        'en' => 'English',
                        _ => 'Русский',
                      },
                      onTap: () =>
                          showProfileLanguageSheet(context, widget.settings),
                    ),
                    ProfileMenuRow(
                      key: const Key('profile-theme'),
                      icon: Icons.dark_mode_outlined,
                      label: s['themeAppRow'],
                      value: switch (widget.settings.themeMode) {
                        ThemeMode.light => s['themeLight'],
                        ThemeMode.dark => s['themeDark'],
                        ThemeMode.system => s['themeSystem'],
                      },
                      onTap: () =>
                          showProfileThemeSheet(context, widget.settings),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.md),
                ProfileMenuCard(
                  children: [
                    ProfileMenuRow(
                      key: const Key('profile-app-settings'),
                      icon: Icons.settings_outlined,
                      label: s['appSettingsTitle'],
                      onTap: () => _push(
                        ProfileAppSettingsScreen(
                          settings: widget.settings,
                          api: widget.api,
                          onSignOut: widget.onSignOut,
                        ),
                      ),
                    ),
                    ProfileMenuRow(
                      key: const Key('profile-security'),
                      icon: Icons.shield_outlined,
                      label: s['securityTitle'],
                      onTap: () => _push(const ProfileSecurityScreen()),
                    ),
                    ProfileMenuRow(
                      key: const Key('profile-company'),
                      icon: Icons.business_outlined,
                      label: s['companyInfo'],
                      onTap: () => _push(ProfileCompanyScreen(api: widget.api)),
                    ),
                    ProfileMenuRow(
                      key: const Key('profile-reviews'),
                      icon: Icons.star_outline,
                      label: s['reviewsTitle'],
                      onTap: () => _push(ReviewsScreen(api: widget.api)),
                    ),
                    ProfileMenuRow(
                      key: const Key('profile-disputes'),
                      icon: Icons.gavel_outlined,
                      label: s['disputesTitle'],
                      onTap: () => _push(DisputesScreen(api: widget.api)),
                    ),
                    ProfileMenuRow(
                      key: const Key('profile-support'),
                      icon: Icons.support_agent_outlined,
                      label: s['supportRequestsTitle'],
                      onTap: () => _push(SupportScreen(api: widget.api)),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.md),
                ProfileMenuCard(
                  children: [
                    ProfileMenuRow(
                      key: const Key('profile-help'),
                      icon: Icons.help_outline,
                      label: s['helpTitle'],
                      onTap: () => _push(ProfileHelpScreen(api: widget.api)),
                    ),
                    if (BeautyInviteScope.offered(context) case final invite?)
                      ProfileMenuRow(
                        key: const Key('profile-beauty-invite'),
                        icon: Icons.content_cut,
                        label: BeautyStrings.of(context)['inviteTitle'],
                        onTap: () => invite.open(context),
                      ),
                    ProfileMenuRow(
                      key: const Key('profile-about'),
                      icon: Icons.description_outlined,
                      label: s['aboutApp'],
                      value: s['versionLabel'].replaceAll(
                        '{v}',
                        AppConfig.version,
                      ),
                      onTap: () => showProfileAbout(context),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.lg),
                ProfileRefCard(
                  padding: EdgeInsets.zero,
                  child: InkWell(
                    key: const Key('sign-out'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: _signOut,
                    child: Padding(
                      padding: const EdgeInsets.all(ZSpace.md),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.logout,
                            color: ProPalette.alertRed,
                            size: 22,
                          ),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(
                            child: Text(
                              s['signOut'],
                              style: t.titleMedium?.copyWith(
                                color: ProPalette.alertRed,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: ZSpace.lg),
                if (AppConfig.environmentLabel.isNotEmpty)
                  Text(
                    '${s['environment']}: ${AppConfig.environmentLabel}',
                    style: t.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
