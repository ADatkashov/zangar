import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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
    final s = Strings.of(context);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(s['notificationsTitle'])),
          body: NotificationsView(
            load: widget.api.notifications,
            markRead: widget.api.markNotificationsRead,
            title: s['notificationsTitle'],
            describe: (n) => describeFeedItem(n, (k) => s[k]),
            formatWhen: (t) => formatWhen(s.lang, t),
            emptyTitle: s['notificationsEmptyTitle'],
            emptyBody: s['notificationsEmptyBody'],
            failedText: s['notificationsFailed'],
            retryLabel: s['retry'],
          ),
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

  Future<void> _signOut() async {
    final s = Strings.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s['logoutTitle']),
        content: Text(s['logoutBody']),
        actions: [
          TextButton(
            key: const Key('logout-cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s['cancel']),
          ),
          FilledButton(
            key: const Key('logout-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s['logoutConfirm']),
          ),
        ],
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
                label: s['specialization'],
                subtitle: me?.specialtyFor(s.lang),
                onTap: () => _push(const _SpecializationScreen()),
              ),
              _MenuRow(
                key: const Key('profile-verification'),
                icon: Icons.verified_user_outlined,
                label: s['verificationTitle'],
                pill: _verifiedPill(s, me),
                onTap: () => _push(const _SecurityScreen()),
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
                onTap: () => _push(const _HelpScreen()),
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
    final initials = (me?.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join()) ?? '';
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
                      child: CustomPaint(painter: _SilhouettePainter(initials.isEmpty ? null : initials)),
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
                constraints: const BoxConstraints(maxWidth: 150),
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

/// Neutral avatar placeholder: soft mint ground, shoulders and head in emerald. Initials are not used because the
/// mock shows a portrait; a silhouette says "no photo" without inventing a person.
class _SilhouettePainter extends CustomPainter {
  _SilhouettePainter(this.initials);
  final String? initials;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p = Paint()..color = const Color(0xFF047857);
    canvas.drawCircle(Offset(w / 2, h * 0.38), w * 0.2, p);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.14, h)
        ..quadraticBezierTo(w * 0.14, h * 0.62, w / 2, h * 0.62)
        ..quadraticBezierTo(w * 0.86, h * 0.62, w * 0.86, h)
        ..close(),
      p,
    );
  }

  @override
  bool shouldRepaint(_SilhouettePainter old) => old.initials != initials;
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
                  ZCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.business_outlined, color: z.primary),
                            const SizedBox(width: ZSpace.sm),
                            Expanded(
                              child: Text(
                                _me!.partnerName,
                                key: const Key('company-name'),
                                style: t.titleLarge,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: ZSpace.xs),
                        ZStatusBadge(
                          kind: ZStatusKind.success,
                          label: s['companyConnected'],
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
                  TextField(
                    key: const Key('my-name'),
                    readOnly: true,
                    controller: TextEditingController(text: _me!.name),
                    decoration: InputDecoration(labelText: s['account']),
                  ),
                  const SizedBox(height: ZSpace.sm),
                  TextField(
                    key: const Key('my-company'),
                    readOnly: true,
                    controller: TextEditingController(text: _me!.partnerName),
                    decoration: InputDecoration(labelText: s['companyInfo']),
                  ),
                  const SizedBox(height: ZSpace.md),
                  Text(s['myDataNote']),
                ],
              ],
            ),
    );
  }
}

class _SpecializationScreen extends StatelessWidget {
  const _SpecializationScreen();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['specialization'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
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
      ),
    );
  }
}

class _SecurityScreen extends StatelessWidget {
  const _SecurityScreen();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['securityTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['securityBody']),
          const SizedBox(height: ZSpace.md),
          _MenuCard(
            children: [
              _MenuRow(
                key: const Key('security-passkey'),
                icon: Icons.fingerprint,
                label: s['passkeyTitle'],
                onTap: () => _push(context, const _PasskeyScreen()),
              ),
              _MenuRow(
                key: const Key('security-devices'),
                icon: Icons.devices_outlined,
                label: s['devicesTitle'],
                onTap: () => _push(context, const _DevicesScreen()),
              ),
            ],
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
    return Scaffold(
      appBar: AppBar(title: Text(s['passkeyTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [Text(s['passkeyBody'])],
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
                const Icon(Icons.smartphone_outlined),
                const SizedBox(width: ZSpace.md),
                Expanded(child: Text(s['thisDevice'], style: t.titleMedium)),
                ZStatusBadge(kind: ZStatusKind.success, label: s['published']),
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
  const _HelpScreen();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['helpTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['helpBody']),
          const SizedBox(height: ZSpace.md),
          Text(s['supportBody'], key: const Key('support-body')),
          const SizedBox(height: ZSpace.md),
          for (final n in [1, 2, 3, 4])
            Card(
              child: ExpansionTile(
                key: Key('faq-$n'),
                title: Text(s['faq${n}Q']),
                children: [ListTile(title: Text(s['faq${n}A']))],
              ),
            ),
        ],
      ),
    );
  }
}
