import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../config.dart';
import '../orders/models.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import 'company_profile.dart';

/// Company profile hub (reference 64), theme, language, help and sign-out.
/// Shows no tokens and no personal data.
///
/// The hub is fed by the partner profile (falling back to the onboarding application);
/// editing goes through `PUT /partner/profile` when the host wires [onEditCompany].
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.settings,
    required this.onSignOut,
    this.companyLoader,
    this.scheduleLoader,
    this.onOpenReviews,
    this.onOpenDisputes,
    this.onOpenNotifications,
    this.onEditCompany,
  });
  final AppSettings settings;
  final VoidCallback onSignOut;

  /// Opens the customer-reviews screen; null hides the entry row (widget-test hosts without an orders API).
  final VoidCallback? onOpenReviews;

  /// Opens the partner disputes list; null hides the entry row.
  final VoidCallback? onOpenDisputes;

  /// Opens the notifications feed; null hides the entry row.
  final VoidCallback? onOpenNotifications;

  /// Opens the company edit form for the loaded profile; null keeps the honest
  /// "editing unavailable" note (hosts without an onboarding/partner API).
  final Future<bool> Function(CompanyProfile profile)? onEditCompany;

  /// Loads the read-only company profile for a language. Null hides the hub
  /// (hosts that have no onboarding API, e.g. older widget tests).
  final Future<CompanyProfile> Function(String lang)? companyLoader;

  /// The partner's weekly working schedule for the «График работы» row; null hides the row.
  final Future<List<WorkDay>> Function()? scheduleLoader;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

const _violet = Color(0xFF7025EF);
const _violetDeep = Color(0xFF5B21B6);
const _violetSoft = Color(0xFF8B5CF6);

class _ProfileScreenState extends State<ProfileScreen> {
  Future<CompanyProfile>? _future;
  String? _futureLang;
  CompanyProfile? _loadedProfile;
  Future<List<WorkDay>>? _scheduleFuture;

  Future<CompanyProfile> _loadFor(String lang) {
    if (_future == null || _futureLang != lang) {
      _futureLang = lang;
      _future = widget.companyLoader!(lang);
    }
    return _future!;
  }

  Future<List<WorkDay>> _schedule() => _scheduleFuture ??= widget.scheduleLoader!();

  void _retry() => setState(() {
    _future = null;
    _futureLang = null;
    _loadedProfile = null;
    _scheduleFuture = null;
  });

  Future<void> _editCompany() async {
    final profile = _loadedProfile;
    if (profile == null || widget.onEditCompany == null) return;
    final changed = await widget.onEditCompany!(profile);
    if (changed && mounted) _retry();
  }

  void _openSupport(Strings s) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s['supportTitle']),
        content: Text(s['supportBody'], key: const Key('support-body')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close'])),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: Column(
        children: [
          _header(s),
          Expanded(
            child: ListenableBuilder(
              listenable: widget.settings,
              builder: (context, _) => ListView(
                key: const Key('profile'),
                padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
                children: [
                  if (widget.companyLoader != null) ...[
                    _companyHub(s),
                    const SizedBox(height: ZSpace.lg),
                  ],
                  _groupCard(s),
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
          ),
        ],
      ),
    );
  }

  /// Violet reference header: sparkle + wordmark, centered title, overflow menu (edit).
  Widget _header(Strings s) {
    final t = Theme.of(context).textTheme;
    final canEdit = widget.onEditCompany != null && _loadedProfile != null;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_violetDeep, _violet, _violetSoft],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.sm, ZSpace.md),
          child: Column(
            children: [
              Row(
                children: [
                  const ZangarSparkleMark(size: 28, colors: [Colors.white, Color(0xFFE9E4FF), Color(0xFFCDBFFF)]),
                  const SizedBox(width: ZSpace.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'ZANGAR',
                        style: t.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'BUSINESS',
                          style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1.4),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    key: const Key('company-menu'),
                    tooltip: s['companyEdit'],
                    icon: const Icon(Icons.more_horiz, color: Colors.white),
                    enabled: canEdit,
                    onSelected: (_) => _editCompany(),
                    itemBuilder: (context) => [
                      PopupMenuItem(value: 'edit', child: Text(s['companyEdit'])),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                s['companyTitle'],
                textAlign: TextAlign.center,
                style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _companyHub(Strings s) {
    return FutureBuilder<CompanyProfile>(
      future: _loadFor(s.lang),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          _loadedProfile = snapshot.data;
          return _companyCard(s, snapshot.data!);
        }
        if (snapshot.hasError) {
          final t = Theme.of(context).textTheme;
          final z = ZangarColors.of(context);
          return _RefCard(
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final title = profile.tradeName ?? profile.legalName ?? s['account'];
    final canEdit = widget.onEditCompany != null;
    final hasStatus = profile.status.isNotEmpty;

    Widget section(String heading, List<(IconData, String, String?)> rows) {
      final visible = [for (final r in rows) if (r.$3 != null) r];
      if (visible.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: ZSpace.md),
          Text(heading, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: ZSpace.sm),
          _RefCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 56, color: z.outline.withValues(alpha: 0.6)),
                  InkWell(
                    onTap: canEdit ? _editCompany : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                      child: Row(
                        children: [
                          Icon(visible[i].$1, color: _violet, size: 22),
                          const SizedBox(width: ZSpace.sm),
                          Flexible(
                            child: Text(
                              visible[i].$2,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodyMedium,
                            ),
                          ),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(
                            child: Text(
                              visible[i].$3!,
                              key: Key('company-row-${visible[i].$2}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: t.bodyMedium?.copyWith(color: z.muted),
                            ),
                          ),
                          if (canEdit) ...[
                            const SizedBox(width: ZSpace.xs),
                            Icon(Icons.chevron_right, color: z.muted, size: 18),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      key: const Key('company-hub'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RefCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            key: const Key('company-edit'),
            onTap: canEdit ? _editCompany : null,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(ZSpace.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.business_outlined, color: _violet, size: 28),
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          key: const Key('company-trade-name'),
                          style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (profile.legalName != null && profile.legalName != profile.tradeName)
                          Text(
                            profile.legalName!,
                            key: const Key('company-legal-name'),
                            style: t.bodyMedium?.copyWith(color: z.muted),
                          ),
                        if (hasStatus) ...[
                          const SizedBox(height: ZSpace.xs),
                          _statusPill(s, profile.status),
                        ],
                      ],
                    ),
                  ),
                  if (canEdit) Icon(Icons.chevron_right, color: z.muted),
                ],
              ),
            ),
          ),
        ),
        if (profile.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.md),
            child: _RefCard(
              child: Text(
                s['companyEmpty'],
                key: const Key('company-empty'),
                style: t.bodyMedium?.copyWith(color: z.muted),
              ),
            ),
          )
        else ...[
          section(s['companyInfoTitle'], [
            (Icons.calendar_month_outlined, s['companySector'], profile.sector),
            (Icons.grid_view_outlined, s['companyDescription'], profile.description),
            (Icons.location_on_outlined, s['companyCity'], profile.city),
          ]),
          section(s['companyContactsTitle'], [
            (Icons.phone_outlined, s['companyPhone'], profile.phone),
            (Icons.chat_outlined, s['companyWhatsapp'], profile.whatsapp),
          ]),
          section(s['companyAddressTitle'], [
            (Icons.place_outlined, s['address'], profile.address),
          ]),
          if (widget.scheduleLoader != null) _scheduleSection(s, canEdit),
        ],
        if (!canEdit)
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: Text(
              s['companyEditBlocked'],
              key: const Key('company-edit-blocked'),
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ),
      ],
    );
  }

  Widget _statusPill(Strings s, String status) {
    final active = status == 'ACTIVE';
    return Container(
      key: const Key('company-status'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFD9FBE7) : ZangarColors.of(context).skeleton,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? Icons.check_circle : Icons.info_outline,
            size: 13,
            color: active ? const Color(0xFF067647) : ZangarColors.of(context).muted,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              active ? s['companyStatusActive'] : status,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? const Color(0xFF067647) : ZangarColors.of(context).muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// «График работы» row from the partner schedule; failures hide the row (the address
  /// section above still renders).
  Widget _scheduleSection(Strings s, bool canEdit) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return FutureBuilder<List<WorkDay>>(
      future: _schedule(),
      builder: (context, snapshot) {
        final days = snapshot.data;
        if (days == null || days.isEmpty) return const SizedBox.shrink();
        final value = _formatSchedule(s, days);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: ZSpace.md),
            _RefCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                onTap: canEdit ? _editCompany : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month_outlined, color: _violet, size: 22),
                      const SizedBox(width: ZSpace.sm),
                      Flexible(
                        child: Text(
                          s['scheduleTitle'],
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Text(
                          value,
                          key: const Key('company-row-schedule'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      ),
                      if (canEdit) ...[
                        const SizedBox(width: ZSpace.xs),
                        Icon(Icons.chevron_right, color: z.muted, size: 18),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Compact week range: consecutive days with identical hours group into «Пн–Сб, 09:00–19:00».
  String _formatSchedule(Strings s, List<WorkDay> days) {
    final byWeekday = <int, WorkDay>{for (final d in days) d.weekday: d};
    final groups = <String>[];
    var start = 1;
    while (start <= 7) {
      final first = byWeekday[start];
      if (first == null) {
        start++;
        continue;
      }
      var end = start;
      while (end < 7) {
        final next = byWeekday[end + 1];
        if (next == null || next.start != first.start || next.end != first.end) break;
        end++;
      }
      final label = start == end ? s['wd$start'] : '${s['wd$start']}–${s['wd$end']}';
      groups.add('$label, ${first.start}–${first.end}');
      start = end + 1;
    }
    return groups.join('; ');
  }

  /// Account / notifications / reviews / disputes / support rows in one reference card.
  Widget _groupCard(Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final rows = <Widget>[];
    void addRow(Widget row) {
      if (rows.isNotEmpty) rows.add(Divider(height: 1, indent: 56, color: z.outline.withValues(alpha: 0.6)));
      rows.add(row);
    }

    Widget row({
      required Key key,
      required IconData icon,
      required String title,
      String? subtitle,
      VoidCallback? onTap,
      Key? titleKey,
    }) =>
        InkWell(
          key: key,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
            child: Row(
              children: [
                Icon(icon, color: _violet, size: 22),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, key: titleKey, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      if (subtitle != null) Text(subtitle, style: t.bodySmall?.copyWith(color: z.muted)),
                    ],
                  ),
                ),
                if (onTap != null) Icon(Icons.chevron_right, color: z.muted, size: 18),
              ],
            ),
          ),
        );

    addRow(row(
      key: const Key('account-row'),
      icon: Icons.person_outline,
      title: s['account'],
      subtitle: s['signedInBody'],
      titleKey: const Key('account'),
    ));
    if (widget.onOpenNotifications != null) {
      addRow(row(
        key: const Key('open-notifications'),
        icon: Icons.notifications_outlined,
        title: s['notificationsTitle'],
        subtitle: s['notificationsRowSub'],
        onTap: widget.onOpenNotifications,
      ));
    }
    if (widget.onOpenReviews != null) {
      addRow(row(
        key: const Key('open-reviews'),
        icon: Icons.star_outline,
        title: s['reviewsTitle'],
        onTap: widget.onOpenReviews,
      ));
    }
    if (widget.onOpenDisputes != null) {
      addRow(row(
        key: const Key('open-disputes'),
        icon: Icons.gavel_outlined,
        title: s['disputesTitle'],
        onTap: widget.onOpenDisputes,
      ));
    }
    addRow(row(
      key: const Key('open-support'),
      icon: Icons.support_agent_outlined,
      title: s['supportTitle'],
      subtitle: s['supportRowSub'],
      onTap: () => _openSupport(s),
    ));

    return _RefCard(
      padding: EdgeInsets.zero,
      child: Column(children: rows),
    );
  }
}

/// White reference card (20dp radius) over the page background; theme-aware surface.
class _RefCard extends StatelessWidget {
  const _RefCard({super.key, required this.child, this.padding = const EdgeInsets.all(ZSpace.md)});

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
