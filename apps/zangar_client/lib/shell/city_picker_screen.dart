import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/theme.dart';
import 'city_api.dart';

/// Photo-grid city selector (owner-selected variant): pick a city, it is saved
/// server-side (`PUT /me/profile/city`) and the caller reloads Home. Tiles use
/// gradients and landmark icons until licensed city photography is supplied
/// as server data; names always come from the server, localized.
class CityPickerScreen extends StatefulWidget {
  const CityPickerScreen({super.key, required this.api, required this.lang, this.currentSlug});

  final CitiesApi api;
  final String lang;
  final String? currentSlug;

  @override
  State<CityPickerScreen> createState() => _CityPickerScreenState();
}

class _CityPickerScreenState extends State<CityPickerScreen> {
  List<CityOption>? _cities;
  Object? _error;
  String _query = '';
  String? _busy;
  bool _saveFailed = false;

  static const _icons = <String, IconData>{
    'almaty': Icons.landscape_outlined,
    'astana': Icons.account_balance_outlined,
    'shymkent': Icons.apartment_outlined,
    'aktobe': Icons.factory_outlined,
    'karaganda': Icons.terrain_outlined,
    'pavlodar': Icons.waves_outlined,
  };

  static const _gradients = <List<Color>>[
    [Color(0xFF7C4DFF), Color(0xFF4F46E5)],
    [Color(0xFF38BDF8), Color(0xFF2563EB)],
    [Color(0xFF34D399), Color(0xFF0D9488)],
    [Color(0xFFF59E0B), Color(0xFFEA580C)],
    [Color(0xFFF472B6), Color(0xFF9333EA)],
    [Color(0xFF60A5FA), Color(0xFF0891B2)],
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final cities = await widget.api.cities(widget.lang);
      if (!mounted) return;
      setState(() => _cities = cities);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  Future<void> _select(CityOption city) async {
    if (_busy != null) return;
    setState(() {
      _busy = city.slug;
      _saveFailed = false;
    });
    try {
      await widget.api.setCity(city.slug);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _saveFailed = true;
      });
    }
  }

  List<CityOption> get _filtered {
    final all = _cities ?? const <CityOption>[];
    if (_query.isEmpty) return all;
    return [for (final c in all) if (c.name.toLowerCase().contains(_query) || c.slug.contains(_query)) c];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: Column(
        children: [
          Container(
            height: 132,
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFF7C4DFF), Color(0xFF4F46E5)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: const Center(child: Icon(Icons.landscape_outlined, size: 56, color: Colors.white70)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Column(
              children: [
                Text(s['cityPickerTitle'], style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: ZSpace.xs),
                Text(s['cityPickerBody'], style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: z.muted), textAlign: TextAlign.center),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
            child: TextField(
              key: const Key('city-search'),
              decoration: InputDecoration(hintText: s['citySearch'], prefixIcon: const Icon(Icons.search)),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
          if (_saveFailed)
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
              child: Text(s['cityPickerSaveError'], key: const Key('city-set-error'), style: TextStyle(color: z.danger)),
            ),
          if (_cities != null && _currentCity() != null) _currentCard(s, z, _currentCity()!),
          if (_cities != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
              child: Align(alignment: Alignment.centerLeft, child: Text(s['cityPopular'], style: Theme.of(context).textTheme.titleMedium)),
            ),
          Expanded(child: _body(s, z)),
        ],
      ),
    );
  }

  CityOption? _currentCity() {
    for (final c in _cities ?? const <CityOption>[]) {
      if (c.slug == widget.currentSlug) return c;
    }
    return null;
  }

  Widget _currentCard(Strings s, ZangarColors z, CityOption city) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
      child: ZCard(
        key: const Key('city-current'),
        onTap: () => _select(city),
        child: Row(
          children: [
            Icon(_icons[city.slug] ?? Icons.location_on_outlined, color: z.primary),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(city.name, style: Theme.of(context).textTheme.titleMedium),
                  Text(s['cityCurrent'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
              child: const Icon(Icons.check, size: 14, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(Strings s, ZangarColors z) {
    if (_cities == null && _error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s['cityPickerError'], textAlign: TextAlign.center),
            const SizedBox(height: ZSpace.md),
            FilledButton(key: const Key('city-retry'), onPressed: _load, child: Text(s['retry'])),
          ],
        ),
      );
    }
    if (_cities == null) {
      return const Center(child: CircularProgressIndicator(key: Key('city-loading')));
    }
    final items = _filtered;
    if (items.isEmpty) {
      return Center(child: Text(s['cityPickerEmpty'], key: const Key('city-empty')));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(ZSpace.md),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: ZSpace.md,
        mainAxisSpacing: ZSpace.md,
        childAspectRatio: 1.45,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) => _tile(items[i], z),
    );
  }

  Widget _tile(CityOption city, ZangarColors z) {
    final selected = city.slug == widget.currentSlug;
    final busy = _busy == city.slug;
    final gradient = _gradients[city.slug.hashCode.abs() % _gradients.length];
    return Semantics(
      button: true,
      selected: selected,
      label: city.name,
      child: ZCard(
        key: ValueKey('city-${city.slug}'),
        onTap: busy ? null : () => _select(city),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(ZSpace.radius),
              ),
              child: Center(
                child: busy
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Icon(_icons[city.slug] ?? Icons.location_city_outlined, size: 32, color: Colors.white70),
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(city.name, style: Theme.of(context).textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis)),
            if (selected) ...[
              const SizedBox(width: ZSpace.xs),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
                child: const Icon(Icons.check, size: 14, color: Colors.white),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
