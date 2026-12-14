import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../config.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import 'company_profile.dart';

/// Company hub, theme, language, help and sign-out. Shows no tokens and no personal data.
///
/// The hub is fed by the partner profile (falling back to the onboarding application);
/// editing goes through `PUT /partner/profile` when the host wires [onEditCompany].
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.settings,
    required this.onSignOut,
    this.companyLoader,
    this.onOpenReviews,
    this.onOpenDisputes,
    this.onEditCompany,
  });
  final AppSettings settings;
  final VoidCallback onSignOut;

  /// Opens the customer-reviews screen; null hides the entry row (widget-test hosts without an orders API).
  final VoidCallback? onOpenReviews;

  /// Opens the partner disputes list; null hides the entry row.
  final VoidCallback? onOpenDisputes;

  /// Opens the company edit form for the loaded profile; null keeps the honest
  /// "editing unavailable" note (hosts without an onboarding/partner API).
  final Future<bool> Function(CompanyProfile profile)? onEditCompany;

  /// Loads the read-only company profile for a language. Null hides the hub
  /// (hosts that have no onboarding API, e.g. older widget tests).
  final Future<CompanyProfile> Function(String lang)? companyLoader;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<CompanyProfile>? _future;
  String? _futureLang;

  Future<CompanyProfile> _loadFor(String lang) {
    if (_future == null || _futureLang != lang) {
      _futureLang = lang;
      _future = widget.companyLoader!(lang);
    }
    return _future!;
  }

  void _retry() => setState(() {
    _future = null;
    _futureLang = null;
  });

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['tabProfile'])),
      body: ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) => ListView(
          key: const Key('profile'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            if (widget.companyLoader != null) ...[
              _companyHub(s),
              const SizedBox(height: ZSpace.lg),
            ],
            ZCard(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: z.primaryContainer,
                    child: Icon(
                      Icons.business_center_outlined,
                      color: z.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s['account'],
                          key: const Key('account'),
                          style: t.titleMedium,
                        ),
                        Text(
                          s['signedInBody'],
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (widget.onOpenReviews != null) ...[
              const SizedBox(height: ZSpace.lg),
              ZCard(
                key: const Key('open-reviews'),
                onTap: widget.onOpenReviews,
                child: Row(
                  children: [
                    Icon(Icons.star_outline, color: z.primary),
                    const SizedBox(width: ZSpace.md),
                    Expanded(child: Text(s['reviewsTitle'], style: t.titleMedium)),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ],
            if (widget.onOpenDisputes != null) ...[
              const SizedBox(height: ZSpace.md),
              ZCard(
                key: const Key('open-disputes'),
                onTap: widget.onOpenDisputes,
                child: Row(
                  children: [
                    Icon(Icons.gavel_outlined, color: z.primary),
                    const SizedBox(width: ZSpace.md),
                    Expanded(child: Text(s['disputesTitle'], style: t.titleMedium)),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ],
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
                        Text(s['supportBody'], key: const Key('support-body')),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.lg),
            FilledButton(
              key: const Key('sign-out'),
              onPressed: widget.onSignOut,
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
      ),
    );
  }

  Widget _companyHub(Strings s) {
    return FutureBuilder<CompanyProfile>(
      future: _loadFor(s.lang),
      builder: (context, snapshot) {
        if (snapshot.hasData) return _companyCard(s, snapshot.data!);
        if (snapshot.hasError) {
          final t = Theme.of(context).textTheme;
          final z = ZangarColors.of(context);
          return ZCard(
            key: const Key('company-error-card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s['companyLoadFailed'],
                  key: const Key('company-error'),
                  style: t.bodyMedium?.copyWith(
                    color: z.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: ZSpace.sm),
                TextButton.icon(
                  key: const Key('company-retry'),
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh),
                  label: Text(s['retry']),
                ),
              ],
            ),
          );
        }
        return const ZSkeleton(key: Key('company-loading'), height: 180);
      },
    );
  }

  Widget _companyCard(Strings s, CompanyProfile profile) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final title = profile.tradeName ?? profile.legalName ?? s['account'];
    final allRows = <(IconData, String, String?)>[
      (Icons.location_on_outlined, s['companyCity'], profile.city),
      (Icons.work_outline, s['companySector'], profile.sector),
      (
        Icons.description_outlined,
        s['companyDescription'],
        profile.description,
      ),
      (Icons.place_outlined, s['address'], profile.address),
      (Icons.phone_outlined, s['companyPhone'], profile.phone),
      (Icons.chat_outlined, s['companyWhatsapp'], profile.whatsapp),
      // Status is the badge on the header card above, not a repeated row.
    ];
    final rows = [
      for (final row in allRows)
        if (row.$3 != null) row,
    ];
    return Column(
      key: const Key('company-hub'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s['companyTitle'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        ZCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: z.primaryContainer,
                  borderRadius: BorderRadius.circular(ZSpace.radius),
                ),
                child: Icon(
                  Icons.business_outlined,
                  color: z.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      key: const Key('company-trade-name'),
                      style: t.titleMedium,
                    ),
                    if (profile.legalName != null &&
                        profile.legalName != profile.tradeName)
                      Text(
                        profile.legalName!,
                        key: const Key('company-legal-name'),
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    if (profile.status.isNotEmpty) ...[
                      const SizedBox(height: ZSpace.xs),
                      ZStatusBadge(
                        key: const Key('company-status'),
                        kind: profile.status == 'ACTIVE'
                            ? ZStatusKind.success
                            : ZStatusKind.neutral,
                        label: profile.status == 'ACTIVE'
                            ? s['companyStatusActive']
                            : profile.status,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        if (profile.isEmpty)
          ZCard(
            child: Text(
              s['companyEmpty'],
              key: const Key('company-empty'),
              style: t.bodyMedium?.copyWith(color: z.muted),
            ),
          )
        else
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  Padding(
                    padding: EdgeInsets.only(
                      top: i == 0 ? 0 : ZSpace.sm,
                      bottom: ZSpace.sm,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(rows[i].$1, color: z.primary),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(rows[i].$2, style: t.titleSmall),
                              Text(
                                rows[i].$3!,
                                key: Key('company-row-${rows[i].$2}'),
                                style: t.bodyMedium?.copyWith(color: z.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: ZSpace.sm),
        if (widget.onEditCompany != null)
          OutlinedButton.icon(
            key: const Key('company-edit'),
            icon: const Icon(Icons.edit_outlined),
            label: Text(s['companyEdit']),
            onPressed: () async {
              final changed = await widget.onEditCompany!(profile);
              if (changed && mounted) _retry();
            },
          )
        else
          Text(
            s['companyEditBlocked'],
            key: const Key('company-edit-blocked'),
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
      ],
    );
  }
}
