import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../config.dart';
import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../ui/disputes_screen.dart';
import '../ui/reviews_screen.dart' show ReviewsScreen, starsRow;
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
  });
  final AppSettings settings;
  final VoidCallback onSignOut;
  final JobsApi api;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  ProMe? _me;
  bool _meFailed = false;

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
      if (mounted) setState(() => _meFailed = true);
    }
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
    final z = ZangarColors.of(context);
    final me = _me;
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) => ListView(
        key: const Key('profile'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: z.primaryContainer,
                  child: Icon(
                    Icons.handyman_outlined,
                    color: z.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        me?.name ?? s['account'],
                        key: const Key('account'),
                        style: t.titleMedium,
                      ),
                      Text(
                        me?.partnerName ?? s['signedInBody'],
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                      if (me != null && me.ratingAvg != null) ...[
                        const SizedBox(height: ZSpace.xs),
                        Row(
                          children: [
                            starsRow(me.ratingAvg!.round()),
                            const SizedBox(width: ZSpace.xs),
                            Text(
                              '${me.ratingAvg!.toStringAsFixed(1).replaceAll('.', ',')} · ${s['reviewsCount']}: ${me.publishedReviews} · ${s['completedJobsLabel']}: ${me.completedJobs}',
                              style: t.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          _MenuCard(
            children: [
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
                key: const Key('profile-company'),
                icon: Icons.business_outlined,
                label: s['companyInfo'],
                onTap: () => _push(_CompanyScreen(api: widget.api)),
              ),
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
                onTap: () => _push(const _SpecializationScreen()),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          _MenuCard(
            children: [
              _MenuRow(
                key: const Key('profile-security'),
                icon: Icons.shield_outlined,
                label: s['securityTitle'],
                onTap: () => _push(const _SecurityScreen()),
              ),
              _MenuRow(
                key: const Key('profile-help'),
                icon: Icons.help_outline,
                label: s['helpTitle'],
                onTap: () => _push(const _HelpScreen()),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.lg),
          Text(s['theme'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(s['themeSystem'], key: const Key('theme-system')),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text(s['themeLight'], key: const Key('theme-light')),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text(s['themeDark'], key: const Key('theme-dark')),
              ),
            ],
            selected: {widget.settings.themeMode},
            onSelectionChanged: (v) => widget.settings.setTheme(v.first),
          ),
          const SizedBox(height: ZSpace.lg),
          Text(s['language'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: 'kk',
                label: Text('Қазақша', key: Key('set-lang-kk')),
              ),
              ButtonSegment(
                value: 'ru',
                label: Text('Русский', key: Key('set-lang-ru')),
              ),
              ButtonSegment(
                value: 'en',
                label: Text('English', key: Key('set-lang-en')),
              ),
            ],
            selected: {s.lang},
            onSelectionChanged: (v) => widget.settings.setLanguage(v.first),
          ),
          const SizedBox(height: ZSpace.lg),
          ZCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: z.muted),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['supportTitle'], style: t.titleMedium),
                      Text(
                        _meFailed ? s['loadFailedBody'] : s['supportBody'],
                        key: const Key('support-body'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          FilledButton(
            key: const Key('sign-out'),
            onPressed: _signOut,
            child: Text(s['signOut']),
          ),
          const SizedBox(height: ZSpace.lg),
          if (AppConfig.environmentLabel.isNotEmpty)
            Text(
              '${s['environment']}: ${AppConfig.environmentLabel}',
              style: t.bodySmall,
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
  Widget build(BuildContext context) => ZCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          children[i],
        ],
      ],
    ),
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return ListTile(
      leading: Icon(icon, color: z.primary),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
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
