import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'destination.dart';
import 'launcher.dart';
import 'nav_app.dart';
import 'strings.dart';

/// Provides the app's [MapsLauncher]. Put it above the app's Navigator so pushed routes see it.
class MapsScope extends InheritedWidget {
  const MapsScope({super.key, required this.launcher, required super.child});

  final MapsLauncher launcher;

  static final MapsLauncher _fallback = MapsLauncher();

  /// The scoped launcher, or a shared one without persistence (widget tests, isolated screens).
  static MapsLauncher of(BuildContext context) => context.getInheritedWidgetOfExactType<MapsScope>()?.launcher ?? _fallback;

  @override
  bool updateShouldNotify(MapsScope oldWidget) => oldWidget.launcher != launcher;
}

/// Opens [destination] in a navigator: the remembered one directly, otherwise a sheet with the installed ones.
/// [address] is only ever copied to the clipboard on the user's tap; it is never sent to a map provider.
Future<void> openInMaps(
  BuildContext context, {
  required MapAction action,
  required MapDestination? destination,
  String? address,
}) async {
  final launcher = MapsScope.of(context);
  final s = MapStrings.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final installed = destination == null ? const <NavApp>[] : await launcher.installed();
  if (destination != null) {
    final preferred = await launcher.preferred();
    if (preferred != null && installed.contains(preferred)) {
      if (await launcher.openApp(preferred, action, destination)) return;
      messenger?.showSnackBar(SnackBar(content: Text(s['openFailed'])));
    }
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _MapsSheet(launcher: launcher, action: action, destination: destination, installed: installed, address: address),
  );
}

class _MapsSheet extends StatefulWidget {
  const _MapsSheet({required this.launcher, required this.action, required this.destination, required this.installed, this.address});

  final MapsLauncher launcher;
  final MapAction action;
  final MapDestination? destination;
  final List<NavApp> installed;
  final String? address;

  @override
  State<_MapsSheet> createState() => _MapsSheetState();
}

class _MapsSheetState extends State<_MapsSheet> {
  bool _remember = false;
  bool _failed = false;
  bool _busy = false;

  Future<void> _open(Future<bool> Function() launch, [NavApp? remember]) async {
    if (_busy) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final ok = await launch();
    if (ok && remember != null && _remember) await widget.launcher.setPreferred(remember);
    if (!mounted) return;
    _busy = false;
    // The screen underneath is untouched, so the user returns to it as they left it.
    if (ok) {
      navigator.pop();
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = MapStrings.of(context);
    final z = ZangarColors.of(context);
    final text = Theme.of(context).textTheme;
    final to = widget.destination;
    final address = widget.address?.trim() ?? '';
    final title = to == null ? s['noPoint'] : (widget.installed.isEmpty ? s[widget.action == MapAction.route ? 'buildRoute' : 'showOnMap'] : s['chooseApp']);
    final hint = to == null ? s['noPointHint'] : (widget.installed.isEmpty ? s['noApps'] : (widget.action == MapAction.route ? s['routeHint'] : null));
    return SingleChildScrollView(
      key: const Key('maps-sheet'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: text.titleMedium?.copyWith(color: z.ink, fontWeight: FontWeight.w700)),
          if (hint != null) ...[const SizedBox(height: ZSpace.xs), Text(hint, style: text.bodySmall?.copyWith(color: z.muted))],
          if (_failed) ...[
            const SizedBox(height: ZSpace.sm),
            Semantics(liveRegion: true, child: Text(s['openFailed'], style: text.bodyMedium?.copyWith(color: z.danger))),
          ],
          const SizedBox(height: ZSpace.sm),
          if (to != null) ...[
            for (final app in widget.installed)
              _Option(
                key: Key('maps-app-${app.name}'),
                badge: NavAppBadge(app),
                label: app.title,
                onTap: () => _open(() => widget.launcher.openApp(app, widget.action, to), app),
              ),
            if (widget.installed.isNotEmpty)
              CheckboxListTile(
                key: const Key('maps-remember'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _remember,
                onChanged: (v) => setState(() => _remember = v ?? false),
                title: Text(s['remember']),
              )
            else
              for (final app in const [NavApp.dgis, NavApp.googleMaps, NavApp.yandexMaps])
                _Option(
                  key: Key('maps-web-${app.name}'),
                  badge: NavAppBadge(app),
                  label: '${app.title} · ${s['openWeb']}',
                  onTap: () => _open(() => widget.launcher.openWeb(app, widget.action, to)),
                ),
          ],
          if (address.isNotEmpty)
            _Option(
              key: const Key('maps-copy-address'),
              badge: CircleAvatar(backgroundColor: z.primaryContainer, child: Icon(Icons.copy_rounded, color: z.onPrimaryContainer)),
              label: s['copyAddress'],
              onTap: () async {
                final navigator = Navigator.of(context);
                final copied = await ZClipboard.copy(context, address, message: s['addressCopied']);
                if (copied && mounted) navigator.pop();
              },
            ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({super.key, required this.badge, required this.label, required this.onTap});

  final Widget badge;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        minTileHeight: ZSpace.minTarget + ZSpace.sm,
        leading: badge,
        title: Text(label),
        trailing: Icon(Icons.chevron_right, color: ZangarColors.of(context).muted),
        onTap: onTap,
      );
}

/// Our own neutral marks in each service's colour; the providers' trademarked logos are not bundled.
class NavAppBadge extends StatelessWidget {
  const NavAppBadge(this.app, {super.key});

  final NavApp app;

  @override
  Widget build(BuildContext context) {
    final (color, ink, mark) = switch (app) {
      NavApp.dgis => (const Color(0xFF1B7F3B), Colors.white, const Text('2G')),
      NavApp.googleMaps => (const Color(0xFF1A73E8), Colors.white, const Text('G')),
      NavApp.yandexMaps => (const Color(0xFFD93025), Colors.white, const Icon(Icons.place, color: Colors.white)),
      NavApp.yandexNavigator => (const Color(0xFFFFD600), const Color(0xFF1A1C1E), const Icon(Icons.navigation, color: Color(0xFF1A1C1E))),
      NavApp.appleMaps => (const Color(0xFF3A3A3C), Colors.white, const Icon(Icons.map, color: Colors.white)),
    };
    return ExcludeSemantics(
      child: CircleAvatar(
        backgroundColor: color,
        child: DefaultTextStyle.merge(style: TextStyle(color: ink, fontWeight: FontWeight.w800), child: mark),
      ),
    );
  }
}

/// «Открыть на карте» and «Построить маршрут» for a backend point. With no point they stay usable only to copy
/// [address]; with neither, nothing is drawn (never a dead control).
class MapActionButtons extends StatelessWidget {
  const MapActionButtons({
    super.key,
    required this.latitude,
    required this.longitude,
    this.address,
    this.showRoute = true,
    this.showPoint = true,
  });

  final double? latitude;
  final double? longitude;
  final String? address;
  final bool showRoute;
  final bool showPoint;

  @override
  Widget build(BuildContext context) {
    final to = MapDestination.tryParse(latitude, longitude);
    if (to == null && (address?.trim().isEmpty ?? true)) return const SizedBox.shrink();
    final s = MapStrings.of(context);
    Widget button(MapAction action, Key key, IconData icon, String label) => OutlinedButton.icon(
          key: key,
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, ZSpace.minTarget)),
          onPressed: () => openInMaps(context, action: action, destination: to, address: address),
          icon: Icon(icon, size: 20),
          label: Text(label, textAlign: TextAlign.center),
        );
    return Wrap(
      spacing: ZSpace.sm,
      runSpacing: ZSpace.sm,
      children: [
        if (showPoint) button(MapAction.show, const Key('map-show'), Icons.map_outlined, s['showOnMap']),
        if (showRoute && to != null) button(MapAction.route, const Key('map-route'), Icons.directions_outlined, s['buildRoute']),
      ],
    );
  }
}

/// Settings row that shows and changes the remembered navigator.
class NavigatorPreferenceTile extends StatefulWidget {
  const NavigatorPreferenceTile({super.key, this.contentPadding});

  final EdgeInsetsGeometry? contentPadding;

  @override
  State<NavigatorPreferenceTile> createState() => _NavigatorPreferenceTileState();
}

class _NavigatorPreferenceTileState extends State<NavigatorPreferenceTile> {
  NavApp? _current;
  MapsLauncher? _launcher;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final launcher = MapsScope.of(context);
    if (launcher == _launcher) return;
    _launcher?.removeListener(_load);
    _launcher = launcher..addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _launcher?.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final value = await _launcher!.preferred();
    if (mounted) setState(() => _current = value);
  }

  Future<void> _choose() async {
    final launcher = _launcher!;
    final s = MapStrings.of(context);
    final installed = await launcher.installed();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final app in <NavApp?>[null, ...installed])
              ListTile(
                key: Key('navigator-choice-${app?.name ?? 'ask'}'),
                contentPadding: EdgeInsets.zero,
                leading: app == null ? const Icon(Icons.help_outline) : NavAppBadge(app),
                title: Text(app?.title ?? s['alwaysAsk']),
                trailing: app == _current ? Icon(Icons.check, color: ZangarColors.of(sheet).primary) : null,
                selected: app == _current,
                onTap: () {
                  launcher.setPreferred(app);
                  Navigator.of(sheet).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = MapStrings.of(context);
    return ListTile(
      key: const Key('navigator-preference'),
      contentPadding: widget.contentPadding,
      leading: const Icon(Icons.navigation_outlined),
      title: Text(s['navigator']),
      subtitle: Text(_current?.title ?? s['alwaysAsk']),
      trailing: const Icon(Icons.chevron_right),
      onTap: _choose,
    );
  }
}
