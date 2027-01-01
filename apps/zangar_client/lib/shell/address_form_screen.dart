import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../checkout/address_map.dart';
import '../checkout/checkout_api.dart' show GeoCity, GeoPlace;
import '../checkout/scope.dart';
import '../service_area.dart';
import '../ui/entry_frame.dart';
import '../ui/strings.dart';
import 'address_book.dart';
import 'address_form_parts.dart';
import 'scope.dart';
import '../ui/unsaved_guard.dart';

/// V3.1 127:104315 add/edit form: name, street, apartment, entrance, floor, comment. «Указать на карте» opens the
/// map in place: search, pin the point, the street follows. An existing address can be deleted here.
class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({super.key, required this.book, this.existing});

  final AddressBook book;
  final SavedAddress? existing;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _map = AddressMapController();
  late final _label = TextEditingController(text: widget.existing?.label ?? '');
  late final _street = TextEditingController(text: widget.existing?.street ?? '');
  late final _apt = TextEditingController(text: widget.existing?.apartment ?? '');
  late final _entrance = TextEditingController(text: widget.existing?.entrance ?? '');
  late final _floor = TextEditingController(text: widget.existing?.floor ?? '');
  late final _comment = TextEditingController(text: widget.existing?.comment ?? '');
  final _searchQuery = TextEditingController();

  GeoCity? _city;
  bool _cityFailed = false;
  double? _pointLat;
  double? _pointLon;
  bool _locating = false;
  bool _streetEdited = false;
  String _programmaticStreet = '';
  bool _streetMissing = false;
  bool _failed = false;
  bool _limit = false;
  bool _busy = false;
  bool _mapOpen = false;
  /// The map point is still the one stored with the address being edited.
  bool _savedPoint = false;
  List<GeoPlace> _results = const [];
  int _searchStamp = 0;
  int _reverseStamp = 0;

  bool _cityLoadStarted = false;

  @override
  void initState() {
    super.initState();
    _pointLat = widget.existing?.latitude;
    _pointLon = widget.existing?.longitude;
    _savedPoint = _pointLat != null;
    _programmaticStreet = _street.text;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_cityLoadStarted) {
      _cityLoadStarted = true;
      _loadCity();
    }
  }

  @override
  void dispose() {
    _map.dispose();
    for (final t in [_label, _street, _apt, _entrance, _floor, _comment, _searchQuery]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCity() async {
    final (home, api) = (ShellScope.of(context).home, CheckoutScope.of(context).api);
    final slug = await home.knownCity() ?? defaultCitySlug;
    try {
      final city = await api.cityBounds(slug);
      if (!mounted) return;
      setState(() {
        _city = city;
        _cityFailed = false;
      });
    } on Object {
      if (mounted) setState(() => _cityFailed = true);
    }
  }

  void _setStreetProgrammatic(String value) {
    _programmaticStreet = value;
    _street.value = TextEditingValue(text: value, selection: TextSelection.collapsed(offset: value.length));
  }

  void _markPoint(double lat, double lon) {
    setState(() {
      _savedPoint = false;
      _pointLat = lat;
      _pointLon = lon;
    });
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final r = await CheckoutScope.of(context).location.current();
      if (!mounted) return;
      if (r.latitude != null && r.longitude != null) {
        _markPoint(r.latitude!, r.longitude!);
        _map.moveTo(r.latitude!, r.longitude!);
        await _reverseAt(r.latitude!, r.longitude!);
      }
    } on Object {
      // No position: the map stays where it is; manual search/pan still works.
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _reverseAt(double lat, double lon) async {
    final city = _city;
    if (city == null || _streetEdited) return;
    final stamp = ++_reverseStamp;
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted || stamp != _reverseStamp || _streetEdited) return;
    try {
      final place = await CheckoutScope.of(context).api.reverse(lat, lon, city: city.slug, lang: Strings.of(context).lang);
      if (!mounted || stamp != _reverseStamp || place == null) return;
      _setStreetProgrammatic(place.street);
    } on Object {
      // Geocoder unavailable: the typed/picked street stays as-is.
    }
  }

  Future<void> _onSearchChanged(String q) async {
    final stamp = ++_searchStamp;
    final city = _city;
    if (city == null || q.trim().length < 3) {
      if (mounted) setState(() => _results = const []);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted || stamp != _searchStamp) return;
    try {
      final found = await CheckoutScope.of(context).api.searchAddress(q.trim(), city: city.slug, lang: Strings.of(context).lang);
      if (!mounted || stamp != _searchStamp) return;
      setState(() => _results = found.take(5).toList());
    } on Object {
      if (mounted && stamp == _searchStamp) setState(() => _results = const []);
    }
  }

  void _applyPlace(GeoPlace p) {
    _markPoint(p.latitude, p.longitude);
    _map.moveTo(p.latitude, p.longitude);
    _setStreetProgrammatic(p.street);
    setState(() {
      _results = const [];
      _streetEdited = false;
    });
    FocusScope.of(context).unfocus();
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_street.text.trim().isEmpty) {
      setState(() => _streetMissing = true);
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
      _limit = false;
    });
    final old = widget.existing;
    final sameStreet = old != null && old.street.trim() == _street.text.trim();
    final lat = _pointLat ?? (sameStreet ? old.latitude : null);
    final lon = _pointLon ?? (sameStreet ? old.longitude : null);
    final hasPoint = lat != null && lon != null;
    final r = await widget.book.save(
      id: old?.id,
      label: _label.text,
      street: _street.text,
      apartment: _apt.text,
      latitude: hasPoint ? lat : null,
      longitude: hasPoint ? lon : null,
      entrance: _entrance.text,
      floor: _floor.text,
      comment: _comment.text,
    );
    if (!mounted) return;
    if (r == AddressSave.saved) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _limit = r == AddressSave.limit;
        _failed = !_limit;
        _busy = false;
      });
    }
  }

  Future<void> _delete() async {
    final old = widget.existing;
    if (old == null || _busy) return;
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    if (await widget.book.remove(old.id)) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (mounted) setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(content: Text(s['addressDeleteFailed'])));
  }

  bool get _dirty {
    final old = widget.existing;
    return !_busy &&
        (_label.text != (old?.label ?? '') ||
            _street.text != (old?.street ?? '') ||
            _apt.text != (old?.apartment ?? '') ||
            _entrance.text != (old?.entrance ?? '') ||
            _floor.text != (old?.floor ?? '') ||
            _comment.text != (old?.comment ?? ''));
  }

  void _onStreetTyped(String v) {
    if (v != _programmaticStreet) _streetEdited = true;
    // The stored point belongs to the stored street: another street typed by hand must not keep it.
    if (_savedPoint && v.trim() != widget.existing?.street.trim()) {
      setState(() {
        _savedPoint = false;
        _pointLat = null;
        _pointLon = null;
      });
    }
    if (_streetMissing) setState(() => _streetMissing = false);
  }

  Widget _field(Key key, String label, TextEditingController controller, TextInputFormatter limit, {String? errorText, ValueChanged<String>? onChanged, Widget? suffix}) => EntryLabelled(
        label: label,
        child: TextField(
          key: key,
          controller: controller,
          inputFormatters: [limit],
          onChanged: onChanged,
          decoration: InputDecoration(errorText: errorText, errorMaxLines: 3, suffixIcon: suffix),
        ),
      );

  List<Widget> _content(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final error = ZV31Text.caption.copyWith(color: z.dangerFg);
    return [
      _field(const Key('address-label'), s['addressLabel'], _label, LengthLimitingTextInputFormatter(40)),
      _field(const Key('address-street'), s['addressStreetLabel'], _street, LengthLimitingTextInputFormatter(200), errorText: _streetMissing ? s['streetRequired'] : null, onChanged: _onStreetTyped, suffix: const Icon(Icons.location_on_outlined)),
      _field(const Key('address-apartment'), s['apartment'], _apt, LengthLimitingTextInputFormatter(20)),
      _field(const Key('address-entrance'), s['coEntrance'], _entrance, LengthLimitingTextInputFormatter(20)),
      _field(const Key('address-floor'), s['coFloor'], _floor, LengthLimitingTextInputFormatter(20)),
      _field(const Key('address-comment'), '${s['coAddressComment']} ${s['coOptional']}', _comment, LengthLimitingTextInputFormatter(300)),
      ZV31ListRow(key: const Key('address-map-open'), title: s['addressPickOnMap'], icon: ZV31Glyph.mapPin, onTap: () => setState(() => _mapOpen = !_mapOpen)),
      if (_mapOpen)
        LayoutBuilder(
          builder: (context, box) => ZHomeScale(unit: ZHomeScale.unitFor(box.maxWidth), child: Builder(builder: (context) => _mapArea(context, s))),
        ),
      if (_limit) Text(s['addressLimit'].replaceAll('{n}', '${AddressBook.maxAddresses}'), key: const Key('address-limit'), style: error),
      if (_failed) Text(s['addressSaveFailed'], key: const Key('address-save-failed'), style: error),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return UnsavedChangesGuard(
      listenable: Listenable.merge([_label, _street, _apt, _entrance, _floor, _comment]),
      dirty: () => _dirty,
      child: EntryFrame(
        title: widget.existing == null ? s['addAddress'] : s['editAddress'],
        backKey: const Key('checkout-back'),
        backLabel: s['detailsBack'],
        onBack: () => Navigator.of(context).maybePop(),
        children: (context) => _content(context, s),
        footer: [
          FilledButton(
            key: const Key('address-save'),
            onPressed: _busy ? null : _save,
            child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(s['saveAddress']),
          ),
          if (widget.existing != null) TextButton(key: const Key('address-delete'), onPressed: _busy ? null : _delete, child: Text(s['delete'])),
        ],
      ),
    );
  }

  Widget _mapArea(BuildContext context, Strings s) {
    final u = context.hpx;
    final z = ZV31.of(context);
    final city = _city;
    if (city == null) {
      return Container(
        key: const Key('address-map-placeholder'),
                height: u(490),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(u(36))),
        child: _cityFailed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s['coOffline'], textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  TextButton(key: const Key('address-city-retry'), onPressed: _loadCity, child: Text(s['coRetry'])),
                ],
              )
            : Text(s['coMapLoading'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      );
    }
    final hasPoint = _pointLat != null && _pointLon != null;
    return ZMapFrame(
      heightUnits: 490,
      locateLabel: s['coLocate'],
      locating: _locating,
      onLocate: _locate,
      map: CheckoutScope.of(context).mapBuilder(
        context,
        controller: _map,
        initialLat: _pointLat ?? city.centerLatitude,
        initialLon: _pointLon ?? city.centerLongitude,
        initialZoom: hasPoint ? 16 : 12.5,
        dark: Theme.of(context).brightness == Brightness.dark,
        onCenter: (lat, lon, byUser) {
          if (byUser) {
            _markPoint(lat, lon);
            _reverseAt(lat, lon);
          }
        },
      ),
      overlay: Stack(
        fit: StackFit.expand,
        children: [
          const MapPinWithRadius(),
          Positioned(
            top: u(20),
            left: u(20),
            right: u(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Material(
                  color: z.surface,
                  elevation: 3,
                  borderRadius: BorderRadius.circular(u(48)),
                  child: TextField(
                    key: const Key('address-map-search'),
                    controller: _searchQuery,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    style: ZV31Text.body.copyWith(color: z.ink),
                    decoration: InputDecoration(
                      hintText: s['addressSearchHint'],
                      hintStyle: ZV31Text.body.copyWith(color: z.ink),
                      prefixIcon: Icon(Icons.search_rounded, size: u(40), color: z.primary),
                      border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false,
                      contentPadding: EdgeInsets.symmetric(vertical: u(22)),
                    ),
                  ),
                ),
                if (_results.isNotEmpty) ...[
                  SizedBox(height: u(12)),
                  Material(
                    color: z.surface,
                    elevation: 3,
                    borderRadius: BorderRadius.circular(u(28)),
                    child: Column(
                      children: [
                        for (var i = 0; i < _results.length; i++) ...[
                          if (i > 0) Divider(height: 1, indent: u(24), endIndent: u(24), color: z.divider),
                          InkWell(
                            key: Key('address-search-result-$i'),
                            borderRadius: BorderRadius.circular(u(20)),
                            onTap: () => _applyPlace(_results[i]),
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(18)),
                              child: Row(
                                children: [
                                  Icon(Icons.location_on_outlined, size: u(36), color: z.primary),
                                  SizedBox(width: u(16)),
                                  Expanded(child: Text(_results[i].label, maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.caption.copyWith(color: z.ink))),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
