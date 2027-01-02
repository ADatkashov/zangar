import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountGlyph;
import '../ui/entry_frame.dart';
import '../ui/strings.dart';
import '../auth/auth_guard.dart';
import '../checkout/scope.dart';
import 'city_api.dart';
import 'scope.dart';

/// V3.1 127:102740 city selector: pick a city, then «Продолжить» saves it server-side (`PUT /me/profile/city`)
/// and pops it (see [openCityPicker]); «Выбрать позже» or back leaves without saving. Names always come from the
/// server, localized.
Future<void> openCityPicker(BuildContext context) async {
  final api = CheckoutScope.of(context).api;
  final server = api is CitiesApi ? api as CitiesApi : const NotConnectedCitiesApi();
  final home = ShellScope.of(context).home;
  final cities = AuthGuard.isSignedIn(context) ? server : GuestCitiesApi(server);
  final picked = await Navigator.of(context).push<CityOption>(
    MaterialPageRoute<CityOption>(builder: (_) => CityPickerScreen(api: cities, lang: Strings.of(context).lang, currentSlug: home.citySlug)),
  );
  if (picked != null) await home.selectCity(picked);
}

/// Callers open it through [openCityPicker].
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
  String? _selectedSlug;
  bool _saving = false;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    _selectedSlug = widget.currentSlug;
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

  void _choose(CityOption city) {
    if (_saving) return;
    setState(() {
      _selectedSlug = city.slug;
      _saveFailed = false;
    });
  }

  Future<void> _confirm() async {
    final slug = _selectedSlug;
    if (slug == null || _saving) return;
    if (slug == widget.currentSlug) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await widget.api.setCity(slug);
      if (!mounted) return;
      Navigator.of(context).pop((_cities ?? const <CityOption>[]).firstWhere((c) => c.slug == slug));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  void _leave() {
    if (!_saving) Navigator.of(context).pop();
  }

  List<CityOption> get _filtered {
    final all = _cities ?? const <CityOption>[];
    if (_query.isEmpty) return all;
    return [for (final c in all) if (c.name.toLowerCase().contains(_query) || c.slug.contains(_query)) c];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return EntryFrame(
      key: const Key('city-picker'),
      title: s['cityPickerTitle'],
      backKey: const Key('city-back'),
      backLabel: s['detailsBack'],
      onBack: _leave,
      children: (context) {
        final z = ZV31.of(context);
        return [
          TextField(
            key: const Key('city-search'),
            style: ZV31Text.bodyStrong.copyWith(color: z.ink),
            decoration: InputDecoration(hintText: s['citySearch'], prefixIcon: const Icon(Icons.search_rounded)),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
          Text(s['cityPickerBody'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          const SizedBox(height: 4),
          ..._body(context, s),
        ];
      },
      footer: [
        if (_saveFailed)
          Builder(builder: (context) => Text(s['cityPickerSaveError'], key: const Key('city-set-error'), textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: ZV31.of(context).dangerFg))),
        FilledButton(
          key: const Key('city-continue'),
          onPressed: _saving ? null : _confirm,
          child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(s['cityContinue']),
        ),
        TextButton(key: const Key('city-later'), onPressed: _saving ? null : _leave, child: Text(s['cityLater'])),
      ],
    );
  }

  List<Widget> _body(BuildContext context, Strings s) {
    if (_cities == null && _error != null) {
      return [
        ZV31State.offline(title: s['cityPickerError']),
        Center(child: OutlinedButton(key: const Key('city-retry'), onPressed: _load, child: Text(s['retry']))),
      ];
    }
    if (_cities == null) return [ZV31Skeleton(key: const Key('city-loading'), label: s['cityPickerTitle'], hero: false)];
    final items = _filtered;
    if (items.isEmpty) return [ZV31State.empty(key: const Key('city-empty'), title: s['cityPickerEmpty'])];
    return [for (final city in items) _row(context, s, city)];
  }

  Widget _row(BuildContext context, Strings s, CityOption city) {
    final z = ZV31.of(context);
    final selected = city.slug == _selectedSlug;
    return Semantics(
      selected: selected,
      child: Row(children: [
        Expanded(
          child: ZV31ListRow(
            key: ValueKey('city-${city.slug}'),
            title: city.name,
            subtitle: city.slug == widget.currentSlug ? s['cityCurrent'] : null,
            leading: AccountGlyph(icon: Icons.location_on_outlined, color: z.ink),
            showChevron: false,
            onTap: _saving ? null : () => _choose(city),
          ),
        ),
        if (selected) Icon(Icons.check_rounded, size: 20, color: z.primary),
      ]),
    );
  }
}
