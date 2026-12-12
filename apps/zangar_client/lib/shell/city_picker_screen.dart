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
      appBar: AppBar(title: Text(s['cityPickerTitle'])),
      body: Column(
        children: [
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
          Expanded(child: _body(s, z)),
        ],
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
        childAspectRatio: 1.08,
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 84,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(ZSpace.radius),
              ),
              child: Stack(
                children: [
                  Center(child: Icon(_icons[city.slug] ?? Icons.location_city_outlined, size: 40, color: Colors.white70)),
                  if (selected)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.check, size: 14, color: Colors.white),
                      ),
                    ),
                  if (busy)
                    const Positioned.fill(
                      child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))),
                    ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.sm),
            Text(city.name, style: Theme.of(context).textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
