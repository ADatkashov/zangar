import 'package:zangar_observability/zangar_observability.dart' show DiagnosticsSetting;

import '../admin/access.dart';
import '../admin/access_scope.dart';
import 'monitoring.dart';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_push/zangar_push.dart';

import '../catalog/catalog_api.dart';
import '../config.dart';
import '../orders/orders_api.dart';
import '../ui/finance_display.dart';
import '../ui/localization/loc.dart';
import '../ui/localization/settings_v31_loc.dart';
import '../ui/settings/v31_parts.dart';
import '../settings/platform_settings_api.dart';
import '../ui/settings/platform_settings_card.dart';
import '../ui/settings/settings_common.dart';
import '../ui/strings.dart';
import '../ui/wired/derive.dart';
import 'app_settings.dart';
import 'shell_layout.dart';

/// Settings (slots 109/114 partial): panel interface (persisted theme/language),
/// session and access (account, environment, sign-out), system dictionaries
/// (active cities, read-only), and an honest note for the areas that have no
/// settings backend contract yet (110-113, 115-117). Shows no tokens/personal data.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.settings, required this.onSignOut, this.catalog, this.orders, this.platform, this.accountElsewhere = false});

  /// The operator's own security section is available: a phone keeps sign-out, app lock and the device choices there.
  final bool accountElsewhere;
  final AppSettings settings;
  final VoidCallback onSignOut;
  final CatalogApi? catalog;
  final ControlOrdersApi? orders;

  /// Platform settings screens; derived from the HTTP orders client when not injected.
  final PlatformSettingsApi? platform;

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final platformApi = platform ?? (orders == null ? null : derivePlatformSettings(orders!));
    if (settingsPhone(context)) return _phone(context, s, z, platformApi);
    return Scaffold(
      backgroundColor: z.bg,
      // Inside the shell the top bar already names the section.
      appBar: isShellCompact(context) || ShellTitle.above(context) ? null : AppBar(title: Text(s['tabSettings'])),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          key: const Key('profile'),
          padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? ZSpace.md : ZSpace.lg),
          children: [
            Text(s['setSubtitle'], style: muted),
            const SizedBox(height: ZSpace.md),
            if (PushSettingsScreen.available()) ...[const DevicePushCard(), const SizedBox(height: ZSpace.md)],
            if (orders case final HttpControlOrdersApi api)
              if (AccessScope.maybeOf(context)?.can(Perm.auditRead) == true) ...[
                V31Pane(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: V31ListRow(
                    leading: const V31IconTile(Icons.monitor_heart_outlined),
                    title: monitoringTitle(s.lang),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MonitoringScreen(api: api))),
                  ),
                ),
                const SizedBox(height: ZSpace.md),
              ],
            if (platformApi != null) ...[PlatformSettingsCard(api: platformApi), const SizedBox(height: ZSpace.md)],
            LayoutBuilder(
              builder: (context, bounds) {
                final interface = _interfaceCard(context, s, z);
                final session = _sessionCard(context, s, z);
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
            V31Pane(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: z.inkMuted),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        V31Heading(s['supportTitle']),
                        Text(s['supportBody'], key: const Key('support-body'), style: muted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (catalog != null) ...[const SizedBox(height: ZSpace.md), _CitiesCard(catalog: catalog!, lang: s.lang)],
            if (orders != null) ...[const SizedBox(height: ZSpace.md), _SystemCard(orders: orders!)],
            const DiagnosticsSetting(),
            const AppLockSetting(padding: EdgeInsets.only(top: ZSpace.md)),
            const SizedBox(height: ZSpace.md),
            V31Pane(
              key: const Key('set-blocked-note-card'),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline, color: z.inkMuted),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Text(s['setBlockedNote'], key: const Key('set-blocked-note'), style: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The phone frame 9615:422282: the platform pages as flat rows. Without a security section the account,
  /// interface and app lock stay under them, so that signing out is always possible.
  Widget _phone(BuildContext context, Strings s, ZV31 z, PlatformSettingsApi? platformApi) {
    final api = orders;
    final monitoring = api is HttpControlOrdersApi && AccessScope.maybeOf(context)?.can(Perm.auditRead) == true;
    return Scaffold(
      backgroundColor: z.bg,
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          key: const Key('profile'),
          padding: const EdgeInsets.only(bottom: ZSpace.md),
          children: [
            SettingsCaption(SettingsV31Strings.of(context)['platform']),
            if (platformApi != null)
              for (final entry in platformEntries(context, platformApi))
                SettingsNavRow(key: Key('set-open-${entry.key}'), title: entry.title, screen: entry.screen),
            if (monitoring)
              SettingsNavRow(
                key: const Key('set-open-monitoring'),
                title: monitoringTitle(s.lang),
                screen: () => MonitoringScreen(api: api),
              ),
            if (!accountElsewhere)
              Padding(
                padding: const EdgeInsets.all(ZSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _interfaceCard(context, s, z),
                    const SizedBox(height: ZSpace.md),
                    _sessionCard(context, s, z),
                    const DiagnosticsSetting(),
                    const AppLockSetting(padding: EdgeInsets.only(top: ZSpace.md)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _interfaceCard(BuildContext context, Strings s, ZV31 z) {
    final label = ZV31Text.caption.copyWith(color: z.inkMuted);
    return V31Card(
      key: const Key('set-interface-card'),
      title: s['setInterface'],
      children: [
        Text(s['language'], style: label),
        const SizedBox(height: 4),
        V31Segments<String>(
          segments: const [('ru', 'Русский', Key('set-lang-ru')), ('kk', 'Қазақша', Key('set-lang-kk')), ('en', 'English', Key('set-lang-en'))],
          selected: s.lang,
          onSelected: settings.setLanguage,
        ),
        const SizedBox(height: 12),
        Text(s['theme'], style: label),
        const SizedBox(height: 4),
        V31Segments<ThemeMode>(
          segments: [
            (ThemeMode.light, s['themeLight'], const Key('theme-light')),
            (ThemeMode.dark, s['themeDark'], const Key('theme-dark')),
            (ThemeMode.system, SettingsV31Strings.of(context)['system'], const Key('theme-system')),
          ],
          selected: settings.themeMode,
          onSelected: settings.setTheme,
        ),
        // A browser has no installed navigators to remember (the console on the web opens web maps).
        if (MapsScope.of(context).supported.isNotEmpty) ...[const SizedBox(height: ZSpace.sm), const NavigatorPreferenceTile(contentPadding: EdgeInsets.zero)],
      ],
    );
  }

  Widget _sessionCard(BuildContext context, Strings s, ZV31 z) {
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return V31Card(
      key: const Key('set-session-card'),
      title: s['setSession'],
      children: [
        Row(
          spacing: 12,
          children: [
            const V31IconTile(Icons.admin_panel_settings_outlined),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s['account'],
                    key: const Key('account'),
                    style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                  ),
                  Text(s['signedInBody'], style: muted),
                ],
              ),
            ),
          ],
        ),
        if (AppConfig.environmentLabel.isNotEmpty) ...[
          const SizedBox(height: ZSpace.sm),
          Text('${s['environment']}: ${AppConfig.environmentLabel}', style: muted),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('sign-out'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: onSignOut,
          icon: const Icon(Icons.logout),
          label: Text(s['signOut']),
        ),
      ],
    );
  }
}

/// The push choices of this device.
class DevicePushCard extends StatelessWidget {
  const DevicePushCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return V31Pane(
      key: const Key('set-notifications-card'),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: V31ListRow(
        key: const Key('open-notification-settings'),
        leading: const V31IconTile(Icons.tune),
        title: pushSettingsTitle(s.lang),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PushSettingsScreen(service: PushService.active!, languageCode: s.lang),
          ),
        ),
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
    final z = ZV31.of(context);
    final body = ZV31Text.body.copyWith(color: z.ink);
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final items = _items;
    return V31Card(
      key: const Key('set-cities-card'),
      title: s['setCities'],
      children: [
        if (_failed)
          Text(s['dirFailed'], key: const Key('set-cities-error'), style: muted)
        else if (items == null)
          ZV31Skeleton(label: s['setCities'], hero: false, rows: 2)
        else if (items.isEmpty)
          Text(s['dirFailed'], key: const Key('set-cities-empty'), style: muted)
        else
          for (final c in items)
            Padding(
              key: Key('set-city-${c.slug}'),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(c.name, style: body, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  Text(c.slug, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ],
              ),
            ),
      ],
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

  Widget _fact(String label, String value) => V31Line(label, value);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final st = _status;
    return V31Card(
      key: const Key('set-system-card'),
      title: s['setSysTitle'],
      trailing: st == null ? null : ZV31StatusTag(st.status, key: const Key('set-system-badge'), tone: st.status == 'UP' ? ZV31Tone.success : ZV31Tone.warning),
      children: [
        if (_failed)
          Row(
            children: [
              Expanded(
                child: Text(s['dirFailed'], key: const Key('set-system-error'), style: muted),
              ),
              TextButton(key: const Key('set-system-retry'), onPressed: _load, child: Text(s['retry'])),
            ],
          )
        else if (st == null)
          ZV31Skeleton(key: const Key('set-system-loading'), label: s['setSysTitle'], hero: false, rows: 2)
        else ...[
          _fact(s['setSysService'], st.service),
          _fact(s['setSysDatabase'], st.database),
          _fact(s['setSysCheckedAt'], formatWhen(s.lang, st.checkedAt)),
          if (st.paymentsProvider.isNotEmpty) _fact(s['setPayProvider'], st.paymentsProvider),
          // Direct mode is always 0%, whatever the configured tariff says.
          if (_direct) ...[
            _fact(Loc.of(context)['pay.filter.mode'], Loc.of(context)['pay.mode.direct']),
            _fact(Loc.of(context)['pay.set.commission'], '0%'),
          ] else
            _fact(s['setPayCommissionBps'], '${st.commissionBps}'),
        ],
        const SizedBox(height: ZSpace.xs),
        Text(s['setSysNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}
