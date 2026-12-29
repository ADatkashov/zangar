import 'package:zangar_observability/zangar_observability.dart' show DiagnosticsSetting;
import '../admin/access.dart';
import '../admin/access_scope.dart';
import 'monitoring.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_push/zangar_push.dart';
import '../account/account_security_api.dart';
import '../catalog/catalog_api.dart';
import '../config.dart';
import '../orders/orders_api.dart';
import '../ui/finance_display.dart';
import '../ui/localization/loc.dart';
import '../settings/platform_settings_api.dart';
import '../ui/settings/platform_settings_card.dart';
import '../ui/strings.dart';
import '../ui/wired/derive.dart';
import 'app_settings.dart';
import 'security_card.dart';
import 'shell_layout.dart';

/// Settings (slots 109/114 partial): panel interface (persisted theme/language),
/// session and access (account, environment, sign-out), system dictionaries
/// (active cities, read-only), and an honest note for the areas that have no
/// settings backend contract yet (110-113, 115-117). Shows no tokens/personal data.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.settings, required this.onSignOut, this.catalog, this.orders, this.accountSecurity, this.platform});
  final AppSettings settings;
  final VoidCallback onSignOut;
  final CatalogApi? catalog;
  final ControlOrdersApi? orders;
  final AccountSecurityApi? accountSecurity;

  /// Platform settings screens; derived from the HTTP orders client when not injected.
  final PlatformSettingsApi? platform;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final platformApi = platform ?? (orders == null ? null : derivePlatformSettings(orders!));
    return Scaffold(
      appBar: isShellCompact(context) ? null : AppBar(title: Text(s['tabSettings'])),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          key: const Key('profile'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            Text(s['setSubtitle'], style: t.bodyMedium?.copyWith(color: z.muted)),
            const SizedBox(height: ZSpace.md),
            if (PushSettingsScreen.available()) ...[
              ZCard(
                key: const Key('set-notifications-card'),
                child: ListTile(
                  key: const Key('open-notification-settings'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.tune),
                  title: Text(pushSettingsTitle(s.lang)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => PushSettingsScreen(service: PushService.active!, languageCode: s.lang))),
                ),
              ),
              const SizedBox(height: ZSpace.md),
            ],
            if (orders case final HttpControlOrdersApi api)
              if (AccessScope.maybeOf(context)?.can(Perm.auditRead) == true) ...[
                ZCard(child: ListTile(
                  leading: const Icon(Icons.monitor_heart_outlined),
                  title: Text(monitoringTitle(s.lang)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => MonitoringScreen(api: api),
                  )),
                )),
                const SizedBox(height: ZSpace.md),
              ],
            if (platformApi != null) ...[
              PlatformSettingsCard(api: platformApi),
              const SizedBox(height: ZSpace.md),
            ],
            LayoutBuilder(
              builder: (context, bounds) {
                final interface = _interfaceCard(context, s, t);
                final session = _sessionCard(context, s, t, z);
                if (bounds.maxWidth >= 900) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: interface),
                      const SizedBox(width: ZSpace.md),
                      Expanded(child: session),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    interface,
                    const SizedBox(height: ZSpace.md),
                    session,
                  ],
                );
              },
            ),
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, color: z.muted),
                const SizedBox(width: ZSpace.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['supportTitle'], style: t.titleMedium),
                  Text(s['supportBody'], key: const Key('support-body')),
                ])),
              ]),
            ),
            if (catalog != null) ...[
              const SizedBox(height: ZSpace.md),
              _CitiesCard(catalog: catalog!, lang: s.lang),
            ],
            if (orders != null) ...[
              const SizedBox(height: ZSpace.md),
              _SystemCard(orders: orders!),
            ],
            const DiagnosticsSetting(),
            const AppLockSetting(padding: EdgeInsets.only(top: ZSpace.md)),
            if (accountSecurity != null) ...[
              const SizedBox(height: ZSpace.md),
              SecurityCard(api: accountSecurity!),
            ],
            const SizedBox(height: ZSpace.md),
            ZCard(
              key: const Key('set-blocked-note-card'),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lock_outline, color: z.muted),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Text(
                    s['setBlockedNote'],
                    key: const Key('set-blocked-note'),
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _interfaceCard(BuildContext context, Strings s, TextTheme t) {
    return ZCard(
      key: const Key('set-interface-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['setInterface'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          Text(s['theme'], style: t.bodyMedium),
          const SizedBox(height: ZSpace.xs),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: ThemeMode.system, label: Text(s['themeSystem'], key: const Key('theme-system'))),
              ButtonSegment(value: ThemeMode.light, label: Text(s['themeLight'], key: const Key('theme-light'))),
              ButtonSegment(value: ThemeMode.dark, label: Text(s['themeDark'], key: const Key('theme-dark'))),
            ],
            selected: {settings.themeMode},
            onSelectionChanged: (v) => settings.setTheme(v.first),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['language'], style: t.bodyMedium),
          const SizedBox(height: ZSpace.xs),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'kk', label: Text('Қазақша', key: Key('set-lang-kk'))),
              ButtonSegment(value: 'ru', label: Text('Русский', key: Key('set-lang-ru'))),
              ButtonSegment(value: 'en', label: Text('English', key: Key('set-lang-en'))),
            ],
            selected: {s.lang},
            onSelectionChanged: (v) => settings.setLanguage(v.first),
          ),
          // A browser has no installed navigators to remember (the console on the web opens web maps).
          if (MapsScope.of(context).supported.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            const NavigatorPreferenceTile(contentPadding: EdgeInsets.zero),
          ],
        ],
      ),
    );
  }

  Widget _sessionCard(BuildContext context, Strings s, TextTheme t, ZangarColors z) {
    return ZCard(
      key: const Key('set-session-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['setSession'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          Row(children: [
            CircleAvatar(radius: 22, backgroundColor: z.primaryContainer, child: Icon(Icons.admin_panel_settings_outlined, color: z.onPrimaryContainer)),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s['account'], key: const Key('account'), style: t.titleSmall),
                Text(s['signedInBody'], style: t.bodyMedium?.copyWith(color: z.muted)),
              ]),
            ),
          ]),
          if (AppConfig.environmentLabel.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            Text('${s['environment']}: ${AppConfig.environmentLabel}', style: t.bodySmall?.copyWith(color: z.muted)),
          ],
          const SizedBox(height: ZSpace.md),
          Align(
            alignment: Alignment.centerRight,
            child: IntrinsicWidth(
              child: FilledButton(key: const Key('sign-out'), onPressed: onSignOut, child: Text(s['signOut'])),
            ),
          ),
        ],
      ),
    );
  }
}

/// Read-only platform cities dictionary (slot 114) from the public cities endpoint.
class _CitiesCard extends StatefulWidget {
  const _CitiesCard({required this.catalog, required this.lang});
  final CatalogApi catalog;
  final String lang;

  @override
  State<_CitiesCard> createState() => _CitiesCardState();
}

class _CitiesCardState extends State<_CitiesCard> {
  List<CityRow>? _items;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_CitiesCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lang != widget.lang) _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.catalog.cities(widget.lang);
      if (mounted) {
        setState(() {
          _items = items;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final items = _items;
    return ZCard(
      key: const Key('set-cities-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['setCities'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (_failed)
            Text(s['dirFailed'], key: const Key('set-cities-error'), style: t.bodyMedium?.copyWith(color: z.muted))
          else if (items == null)
            const ZSkeleton(height: 48)
          else if (items.isEmpty)
            Text(s['dirFailed'], key: const Key('set-cities-empty'), style: t.bodyMedium?.copyWith(color: z.muted))
          else
            for (final c in items)
              Padding(
                key: Key('set-city-${c.slug}'),
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(c.name, style: t.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(c.slug, style: t.bodySmall?.copyWith(color: z.muted)),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// This service's status (slot 116): server-reported liveness + database ping.
/// Other platform services are not aggregated here (no such contract).
class _SystemCard extends StatefulWidget {
  const _SystemCard({required this.orders});
  final ControlOrdersApi orders;

  @override
  State<_SystemCard> createState() => _SystemCardState();
}

class _SystemCardState extends State<_SystemCard> {
  SystemStatus? _status;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool _direct = false;

  Future<void> _load() async {
    try {
      final st = await widget.orders.systemStatus();
      final direct = await isDirectPlatform(deriveFinance(widget.orders));
      if (mounted) {
        setState(() {
          _direct = direct;
          _status = st;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Widget _fact(Strings s, TextTheme t, ZangarColors z, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted))),
            Flexible(child: Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600), textAlign: TextAlign.end)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final st = _status;
    return ZCard(
      key: const Key('set-system-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(s['setSysTitle'], style: t.titleMedium)),
              if (st != null)
                ZStatusBadge(
                  key: const Key('set-system-badge'),
                  kind: st.status == 'UP' ? ZStatusKind.success : ZStatusKind.pending,
                  label: st.status,
                ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          if (_failed)
            Row(
              children: [
                Expanded(child: Text(s['dirFailed'], key: const Key('set-system-error'), style: t.bodyMedium?.copyWith(color: z.muted))),
                TextButton(key: const Key('set-system-retry'), onPressed: _load, child: Text(s['retry'])),
              ],
            )
          else if (st == null)
            const ZSkeleton(key: Key('set-system-loading'), height: 64)
          else ...[
            _fact(s, t, z, s['setSysService'], st.service),
            _fact(s, t, z, s['setSysDatabase'], st.database),
            _fact(s, t, z, s['setSysCheckedAt'], formatWhen(s.lang, st.checkedAt)),
            if (st.paymentsProvider.isNotEmpty) _fact(s, t, z, s['setPayProvider'], st.paymentsProvider),
            // Direct mode is always 0%, whatever the configured tariff says.
            if (_direct) ...[
              _fact(s, t, z, Loc.of(context)['pay.filter.mode'], Loc.of(context)['pay.mode.direct']),
              _fact(s, t, z, Loc.of(context)['pay.set.commission'], '0%'),
            ] else
              _fact(s, t, z, s['setPayCommissionBps'], '${st.commissionBps}'),
          ],
          const SizedBox(height: ZSpace.xs),
          Text(s['setSysNote'], style: t.bodySmall?.copyWith(color: z.muted)),
        ],
      ),
    );
  }
}
