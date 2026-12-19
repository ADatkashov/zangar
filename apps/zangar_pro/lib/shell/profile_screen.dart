import '../ui/pro_chrome.dart';
import '../ui/notifications_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../config.dart';
import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../ui/disputes_screen.dart';
import '../ui/reviews_screen.dart' show ReviewsScreen;
import '../ui/strings.dart';
import '../ui/support_screen.dart';
import 'app_settings.dart';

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
  final VoidCallback? onOpenSchedule;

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
      final now = DateTime.now();
      final count = jobs.where((j) => j.slot.year == now.year && j.slot.month == now.month && j.slot.day == now.day).length;
      setState(() => _todayJobs = count);
    } catch (_) {
      // informational only; the schedule row hides its value
    }
  }

  String _todayJobsLabel(Strings s) {
    final n = _todayJobs ?? 0;
    final key = s.lang == 'ru'
        ? (n == 1
            ? 'todayJobsOne'
            : (n % 10 >= 2 && n % 10 <= 4 && !(n % 100 >= 12 && n % 100 <= 14))
                ? 'todayJobsFew'
                : 'todayJobsMany')
        : (n == 1 ? 'todayJobsOne' : 'todayJobsMany');
    return s[key].replaceAll('{n}', '$n');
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

  Future<void> _openLanguageSheet() async {
    final s = Strings.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final option in const [('kk', 'Қазақша'), ('ru', 'Русский'), ('en', 'English')])
            ListTile(
              key: Key('lang-opt-${option.$1}'),
              leading: Icon(s.lang == option.$1 ? Icons.radio_button_checked : Icons.radio_button_off),
              title: Text(option.$2),
              onTap: () {
                widget.settings.setLanguage(option.$1);
                Navigator.of(context).pop();
              },
            ),
        ]),
      ),
    );
  }

  Future<void> _openThemeSheet() async {
    final s = Strings.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final option in [
            (ThemeMode.system, s['themeSystem'], const Key('theme-opt-system')),
            (ThemeMode.light, s['themeLight'], const Key('theme-opt-light')),
            (ThemeMode.dark, s['themeDark'], const Key('theme-opt-dark')),
          ])
            ListTile(
              key: option.$3,
              leading: Icon(widget.settings.themeMode == option.$1 ? Icons.radio_button_checked : Icons.radio_button_off),
              title: Text(option.$2),
              onTap: () {
                widget.settings.setTheme(option.$1);
                Navigator.of(context).pop();
              },
            ),
        ]),
      ),
    );
  }

  Future<void> _openAbout() async {
    final s = Strings.of(context);
    const version = String.fromEnvironment('APP_VERSION', defaultValue: '1.1.0');
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('about-dialog'),
        title: Text(s['aboutApp']),
        content: Text('${s['versionLabel'].replaceAll('{v}', version)}\n\n${s['aboutBody']}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close'])),
        ],
      ),
    );
  }

  /// Ref 80: sign-out is a bottom sheet (drag handle, close button, rose logout tile,
  /// centered copy, red confirm + grey cancel), not a centered dialog.
  Future<void> _signOut() async {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final yes = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: z.outline,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  key: const Key('logout-close'),
                  onPressed: () => Navigator.pop(ctx, false),
                  icon: const Icon(Icons.close),
                ),
              ),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: dark
                        ? const Color(0xFF3A1A20)
                        : const Color(0xFFFDE6E4),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.logout, color: z.danger, size: 30),
                ),
              ),
              const SizedBox(height: ZSpace.md),
              Text(
                s['logoutTitle'],
                textAlign: TextAlign.center,
                style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                s['logoutBody'],
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: z.muted),
              ),
              const SizedBox(height: ZSpace.lg),
              FilledButton(
                key: const Key('logout-confirm'),
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  backgroundColor: z.danger,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(s['logoutConfirm']),
              ),
              const SizedBox(height: ZSpace.sm),
              FilledButton(
                key: const Key('logout-cancel'),
                onPressed: () => Navigator.pop(ctx, false),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: z.skeleton,
                  foregroundColor: z.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(s['cancelAction']),
              ),
            ],
          ),
        ),
      ),
    );
    if (yes == true) widget.onSignOut();
  }

  void _push(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final me = _me;
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) => Column(
        children: [
          _headerBand(s, me),
          Expanded(
            child: ListView(
              key: const Key('profile'),
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
          _MenuCard(
            children: [
              _MenuRow(
                key: const Key('profile-data'),
                icon: Icons.person_outline,
                label: s['myData'],
                onTap: () => _push(_MyDataScreen(api: widget.api)),
              ),
              _MenuRow(
                key: const Key('profile-spec'),
                icon: Icons.handyman_outlined,
                label: s['specializationsPlural'],
                subtitle: me?.specialtyFor(s.lang),
                onTap: () => _push(_SpecializationScreen(api: widget.api)),
              ),
              _MenuRow(
                key: const Key('profile-verification'),
                icon: Icons.verified_user_outlined,
                label: s['verificationTitle'],
                pill: _verifiedPill(s, me),
                onTap: () => _push(const _SecurityScreen()),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          _MenuCard(
            children: [
              _MenuRow(
                key: const Key('profile-schedule'),
                icon: Icons.calendar_month_outlined,
                label: s['scheduleTitle'],
                value: _todayJobs == null ? null : _todayJobsLabel(s),
                onTap: widget.onOpenSchedule,
              ),
              _MenuRow(
                key: const Key('profile-notifications'),
                icon: Icons.notifications_outlined,
                label: s['notificationsTitle'],
                onTap: _openNotifications,
              ),
              if (PushSettingsScreen.available())
                _MenuRow(
                  key: const Key('profile-notification-settings'),
                  icon: Icons.tune,
                  label: pushSettingsTitle(s.lang),
                  onTap: () => _push(PushSettingsScreen(service: PushService.active!, languageCode: s.lang)),
                ),
              _MenuRow(
                key: const Key('profile-language'),
                icon: Icons.language_rounded,
                label: s['language'],
                value: switch (s.lang) { 'kk' => 'Қазақша', 'en' => 'English', _ => 'Русский' },
                onTap: _openLanguageSheet,
              ),
              _MenuRow(
                key: const Key('profile-theme'),
                icon: Icons.dark_mode_outlined,
                label: s['theme'],
                value: switch (widget.settings.themeMode) {
                  ThemeMode.light => s['themeLight'],
                  ThemeMode.dark => s['themeDark'],
                  ThemeMode.system => s['themeSystem'],
                },
                onTap: _openThemeSheet,
              ),
              _MenuRow(
                key: const Key('profile-security'),
                icon: Icons.shield_outlined,
                label: s['securityTitle'],
                onTap: () => _push(const _SecurityScreen()),
              ),
              _MenuRow(
                key: const Key('profile-company'),
                icon: Icons.business_outlined,
                label: s['companyInfo'],
                onTap: () => _push(_CompanyScreen(api: widget.api)),
              ),
              _MenuRow(
                key: const Key('profile-reviews'),
                icon: Icons.star_outline,
                label: s['reviewsTitle'],
                onTap: () => _push(ReviewsScreen(api: widget.api)),
              ),
              _MenuRow(
                key: const Key('profile-disputes'),
                icon: Icons.gavel_outlined,
                label: s['disputesTitle'],
                onTap: () => _push(DisputesScreen(api: widget.api)),
              ),
              _MenuRow(
                key: const Key('profile-support'),
                icon: Icons.support_agent_outlined,
                label: s['supportRequestsTitle'],
                onTap: () => _push(SupportScreen(api: widget.api)),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          _MenuCard(
            children: [
              _MenuRow(
                key: const Key('profile-help'),
                icon: Icons.help_outline,
                label: s['helpTitle'],
                onTap: () => _push(_HelpScreen(api: widget.api)),
              ),
              _MenuRow(
                key: const Key('profile-about'),
                icon: Icons.description_outlined,
                label: s['aboutApp'],
                value: s['versionLabel'].replaceAll('{v}', const String.fromEnvironment('APP_VERSION', defaultValue: '1.1.0')),
                onTap: _openAbout,
              ),
            ],
          ),
          const SizedBox(height: ZSpace.lg),
          _RefCard(
            padding: EdgeInsets.zero,
            child: InkWell(
              key: const Key('sign-out'),
              borderRadius: BorderRadius.circular(20),
              onTap: _signOut,
              child: Padding(
                padding: const EdgeInsets.all(ZSpace.md),
                child: Row(
                  children: [
                    const Icon(Icons.logout, color: Color(0xFFD92D20), size: 22),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Text(
                        s['signOut'],
                        style: t.titleMedium?.copyWith(color: const Color(0xFFD92D20), fontWeight: FontWeight.w700),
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

  /// Emerald identity band (ref 66): centered title, avatar, name, specialty, rating pill.
  Widget _headerBand(Strings s, ProMe? me) {
    final t = Theme.of(context).textTheme;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF059669), Color(0xFF047857), Color(0xFF065F46)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 2, ZSpace.md, ZSpace.md),
          child: Column(
            children: [
              Text(
                s['tabProfile'],
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'Manrope', fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white, height: 1.3),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  // No licensed photo exists (no photo API, no fake people): a neutral silhouette in the ring of the mock.
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFE3F6EB),
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: ClipOval(
                      child: const ProAvatarSilhouette(),
                    ),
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
                          style: const TextStyle(fontFamily: 'Manrope', fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white, height: 1.25),
                        ),
                        Text(
                          me?.specialtyFor(s.lang) ?? me?.partnerName ?? s['signedInBody'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                        ),
                        const SizedBox(height: ZSpace.xs),
                        Wrap(
                          spacing: ZSpace.sm,
                          runSpacing: ZSpace.xs,
                          children: [
                            if (me != null && me.ratingAvg != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.star, size: 13, color: Color(0xFFF59E0B)),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        me.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ','),
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Color(0xFF047857), fontSize: 12, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (me != null)
                              Text(
                                '${me.completedJobs} ${_lowerFirst(s['completedJobsLabel'])}',
                                style: t.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.9)),
                              ),
                          ],
                        ),
                        if (me != null) ...[
                          const SizedBox(height: ZSpace.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: const Color(0xFF34D399), borderRadius: BorderRadius.circular(999)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    me.available ? s['activeStatus'] : s['takeBreak'],
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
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
                      onPressed: () => _push(_MyDataScreen(api: widget.api)),
                      icon: const Icon(Icons.chevron_right, color: Colors.white, size: 28),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _verifiedPill(Strings s, ProMe? me) {
    if (me == null) return const SizedBox.shrink();
    final verified = me.verified;
    return Container(
      key: const Key('profile-verified-pill'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: verified ? const Color(0xFFD9FBE7) : ZangarColors.of(context).skeleton,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            verified ? Icons.check_circle : Icons.info_outline,
            size: 13,
            color: verified ? const Color(0xFF067647) : ZangarColors.of(context).muted,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              verified ? s['verifiedYes'] : s['notVerified'],
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: verified ? const Color(0xFF067647) : ZangarColors.of(context).muted,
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

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 54, endIndent: 14, color: z.outline.withValues(alpha: 0.6)),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    super.key,
    required this.icon,
    required this.label,
    this.subtitle,
    this.value,
    this.pill,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final String? subtitle;
  final String? value;
  final Widget? pill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 28),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF047857), size: 25),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: z.ink, height: 1.25)),
                    if (subtitle != null)
                      Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: z.muted, height: 1.2)),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (pill != null) Flexible(fit: FlexFit.loose, child: pill!),
                    if (pill != null && value != null) const SizedBox(width: ZSpace.xs),
                    if (value != null)
                      Flexible(
                        fit: FlexFit.loose,
                        child: Text(value!, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: z.muted)),
                      ),
                    if (onTap != null) Icon(Icons.chevron_right, color: z.ink.withValues(alpha: 0.6), size: 24),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lowercases the first letter so a capitalized label reads smoothly after a number («124 выполненных заказов»).
String _lowerFirst(String value) => value.isEmpty ? value : value[0].toLowerCase() + value.substring(1);

/// White reference card (20dp radius) over the page background; theme-aware surface.
class _RefCard extends StatelessWidget {
  const _RefCard({required this.child, this.padding = const EdgeInsets.all(ZSpace.md)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(20),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _CompanyScreen extends StatefulWidget {
  const _CompanyScreen({required this.api});
  final JobsApi api;

  @override
  State<_CompanyScreen> createState() => _CompanyScreenState();
}

class _CompanyScreenState extends State<_CompanyScreen> {
  ProMe? _me;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await widget.api.me();
      if (mounted) setState(() => _me = me);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['companyInfo'])),
      body: _error != null
          ? ZErrorState(
              title: s['loadFailedTitle'],
              message: s['loadFailedBody'],
              retryLabel: s['retry'],
              onRetry: _load,
            )
          : ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                if (_me == null) const ZSkeleton(height: 120),
                if (_me != null) ...[
                  // Ref 68 hero: mint card with the company mark, name and the
                  // connected pill. Requisites/contacts from the mock are not in
                  // the Pro contract (/pro/me carries the partner name only).
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: ProPalette.tile(
                        Theme.of(context).brightness == Brightness.dark,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: z.card,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.apartment_outlined,
                            color: z.primary,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _me!.partnerName,
                                key: const Key('company-name'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: z.primary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      s['companyConnected'],
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ZSpace.md),
                  ZCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.apartment_outlined,
                          color: z.primary,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s['companyNameLabel'],
                                style: t.bodySmall?.copyWith(color: z.muted),
                              ),
                              Text(
                                _me!.partnerName,
                                style: t.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ZSpace.md),
                  Text(
                    s['companyManagedNote'],
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                ],
              ],
            ),
    );
  }
}

String _initials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .take(2)
    .map((w) => w[0].toUpperCase())
    .join();

class _MyDataScreen extends StatefulWidget {
  const _MyDataScreen({required this.api});
  final JobsApi api;

  @override
  State<_MyDataScreen> createState() => _MyDataScreenState();
}

class _MyDataScreenState extends State<_MyDataScreen> {
  ProMe? _me;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await widget.api.me();
      if (mounted) setState(() => _me = me);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['myData'])),
      body: _error != null
          ? ZErrorState(
              title: s['loadFailedTitle'],
              message: s['loadFailedBody'],
              retryLabel: s['retry'],
              onRetry: _load,
            )
          : ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                if (_me == null) const ZSkeleton(height: 120),
                if (_me != null) ...[
                  // Ref 67 composition (avatar + icon-labeled fields) with the
                  // contract's real fields only: name and company, read-only.
                  // Surname/patronymic/phone/email/birthdate/city and photo upload
                  // have no Pro contract fields and are not faked.
                  Center(
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: ProPalette.tile(
                          Theme.of(context).brightness == Brightness.dark,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          _initials(_me!.name),
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: ZangarColors.of(context).primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: ZSpace.md),
                  TextField(
                    key: const Key('my-name'),
                    readOnly: true,
                    controller: TextEditingController(text: _me!.name),
                    decoration: InputDecoration(
                      labelText: s['account'],
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: ZSpace.sm),
                  TextField(
                    key: const Key('my-company'),
                    readOnly: true,
                    controller: TextEditingController(text: _me!.partnerName),
                    decoration: InputDecoration(
                      labelText: s['companyInfo'],
                      prefixIcon: const Icon(Icons.apartment_outlined),
                    ),
                  ),
                  const SizedBox(height: ZSpace.md),
                  Text(s['myDataNote']),
                ],
              ],
            ),
    );
  }
}

/// Ref 69 composition with the contract's real fields only: the specialty lines and
/// experience the company set on the specialist record, plus verification. Category
/// chips, skills, qualification/about blocks and every edit/save affordance from the
/// mock have no Pro contract fields and are not faked.
class _SpecializationScreen extends StatefulWidget {
  const _SpecializationScreen({required this.api});
  final JobsApi api;

  @override
  State<_SpecializationScreen> createState() => _SpecializationScreenState();
}

class _SpecializationScreenState extends State<_SpecializationScreen> {
  ProMe? _me;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await widget.api.me();
      if (mounted) setState(() => _me = me);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  String _experienceLabel(Strings s, int n) {
    final word = switch (s.lang) {
      'ru' =>
        n == 1
            ? s['experienceOne']
            : (n % 10 >= 2 && n % 10 <= 4 && !(n % 100 >= 12 && n % 100 <= 14))
            ? s['experienceFew']
            : s['experienceMany'],
      _ => n == 1 ? s['experienceOne'] : s['experienceMany'],
    };
    return '$n $word';
  }

  Widget _factRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Row(
      children: [
        Icon(icon, color: z.primary, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: t.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: z.ink,
                ),
              ),
              Text(value, style: t.bodyMedium?.copyWith(color: z.muted)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final me = _me;
    final specialty = me?.specialtyFor(s.lang);
    return Scaffold(
      appBar: AppBar(title: Text(s['specialization'])),
      body: _error != null
          ? ZErrorState(
              title: s['loadFailedTitle'],
              message: s['loadFailedBody'],
              retryLabel: s['retry'],
              onRetry: _load,
            )
          : ListView(
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                if (me == null) const ZSkeleton(height: 120),
                if (me != null) ...[
                  if (specialty != null && specialty.isNotEmpty)
                    ZCard(
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: ProPalette.tile(dark),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.handyman_outlined,
                              color: z.primary,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  specialty,
                                  style: t.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  s['mainSpecialization'],
                                  style: t.bodyMedium?.copyWith(
                                    color: z.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (me.experienceYears != null) ...[
                    const SizedBox(height: ZSpace.md),
                    ZCard(
                      child: _factRow(
                        context,
                        Icons.work_outline,
                        s['experienceTitle'],
                        _experienceLabel(s, me.experienceYears!),
                      ),
                    ),
                  ],
                  if (me.verified) ...[
                    const SizedBox(height: ZSpace.md),
                    ZCard(
                      child: _factRow(
                        context,
                        Icons.verified_user_outlined,
                        s['verificationTitle'],
                        s['verifiedYes'],
                      ),
                    ),
                  ],
                  const SizedBox(height: ZSpace.md),
                  ZCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: z.muted),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: Text(s['specNote'])),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _SecurityScreen extends StatelessWidget {
  const _SecurityScreen();

  Widget _securityCard(
    BuildContext context,
    Key key,
    IconData icon,
    String label,
    String subtitle,
    VoidCallback onTap,
  ) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ZCard(
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: ProPalette.tile(dark),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: z.primary, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: t.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodyMedium?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: z.muted, size: 24),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Ref 73 rows (change password, phone confirmation, 2FA/biometric switches,
    // session list, sign-out everywhere) have no Pro identity contract fields:
    // sign-in is phone OTP only, the app stores no password, and the identity
    // SDK exposes no session list here - so only the real Passkey/devices
    // info rows are shown, restyled as separate cards. Nothing is faked.
    return Scaffold(
      appBar: AppBar(title: Text(s['securityTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['securityBody']),
          const SizedBox(height: ZSpace.md),
          _securityCard(
            context,
            const Key('security-passkey'),
            Icons.fingerprint,
            s['passkeyTitle'],
            s['passkeyBody'],
            () => _push(context, const _PasskeyScreen()),
          ),
          const SizedBox(height: ZSpace.sm),
          _securityCard(
            context,
            const Key('security-devices'),
            Icons.devices_outlined,
            s['devicesTitle'],
            s['devicesBody'],
            () => _push(context, const _DevicesScreen()),
          ),
        ],
      ),
    );
  }

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));
}

class _PasskeyScreen extends StatelessWidget {
  const _PasskeyScreen();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: Text(s['passkeyTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          // Ref 74 layout without invented data: the mock's key list, «Активно»
          // pill and add button need a passkey-registry API the SDK does not
          // expose, so the hero and the how-it-works card carry the honest copy.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ProPalette.tile(dark),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: z.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.fingerprint,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['passkeyTitle'], style: t.titleMedium),
                      const SizedBox(height: 2),
                      Text(s['passkeyHeroBody'], style: t.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.shield_outlined, color: z.primary, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      s['passkeyHowTitle'],
                      style: t.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                Text(s['passkeyBody'], style: t.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DevicesScreen extends StatelessWidget {
  const _DevicesScreen();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(s['devicesTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            key: const Key('device-current'),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: ProPalette.tile(
                      Theme.of(context).brightness == Brightness.dark,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.smartphone_outlined,
                    color: ZangarColors.of(context).primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(child: Text(s['thisDevice'], style: t.titleMedium)),
                ZStatusBadge(
                  kind: ZStatusKind.success,
                  label: s['deviceCurrent'],
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['devicesBody']),
        ],
      ),
    );
  }
}

class _HelpScreen extends StatelessWidget {
  const _HelpScreen({required this.api});

  final JobsApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Ref 76 order: orders, payment, estimate, photos, schedule, profile,
    // availability. Icons mirror the mock's per-question glyphs.
    const faqIcons = {
      1: Icons.call_outlined,
      5: Icons.payments_outlined,
      2: Icons.receipt_long_outlined,
      3: Icons.photo_camera_outlined,
      6: Icons.calendar_month_outlined,
      7: Icons.person_outline,
      4: Icons.schedule_outlined,
    };
    return Scaffold(
      appBar: AppBar(title: Text(s['helpTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ProPalette.tile(dark),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['helpHeroTitle'],
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(s['helpHeroBody'], style: t.bodyMedium),
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Icon(Icons.headset_mic, color: z.primary, size: 56),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['helpFaqTitle'],
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: z.ink,
              height: 1.25,
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          ZCard(
            child: Column(
              children: [
                for (final n in [1, 5, 2, 3, 6, 7, 4])
                  ExpansionTile(
                    key: Key('faq-$n'),
                    leading: Icon(
                      faqIcons[n],
                      color: z.primary,
                      size: 24,
                    ),
                    title: Text(s['faq${n}Q']),
                    children: [ListTile(title: Text(s['faq${n}A']))],
                  ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton(
            key: const Key('help-write-support'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SupportScreen(api: api),
              ),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.chat_bubble_outline, size: 24),
                const SizedBox(width: ZSpace.sm),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s['writeToSupport'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelLarge?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        s['supportReplyNote'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['helpBody']),
          const SizedBox(height: ZSpace.sm),
          Text(s['supportBody'], key: const Key('support-body')),
        ],
      ),
    );
  }
}
