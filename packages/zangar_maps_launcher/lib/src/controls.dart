import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'destination.dart';
import 'launcher.dart';
import 'maps_sheet.dart';
import 'nav_app.dart';
import 'scope.dart';
import 'strings.dart';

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
  const NavigatorPreferenceTile({super.key, this.contentPadding, this.leading});

  final EdgeInsetsGeometry? contentPadding;

  /// Replaces the default navigation icon, so an app can use its own icon tile.
  final Widget? leading;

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
      leading: widget.leading ?? const Icon(Icons.navigation_outlined),
      title: Text(s['navigator']),
      subtitle: Text(_current?.title ?? s['alwaysAsk']),
      trailing: const Icon(Icons.chevron_right),
      onTap: _choose,
    );
  }
}
