import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../checkout/address_map.dart';
import '../checkout/checkout_api.dart' show GeoCity, GeoPlace;
import '../checkout/scope.dart';
import '../orders/orders_widgets.dart' show GradientPill;
import '../service_area.dart';
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import 'address_book.dart';
import 'address_form_parts.dart';
import 'scope.dart';
import '../ui/unsaved_guard.dart';

/// Map-first add/edit form (ref 33): search on the map, pin the point, then street,
/// apartment/entrance/floor, comment. The label is preserved untouched on edit and left
/// empty for new addresses (the reference form has no label field).
class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({super.key, required this.book, this.existing});

  final AddressBook book;
  final SavedAddress? existing;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _map = AddressMapController();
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
    for (final t in [_street, _apt, _entrance, _floor, _comment, _searchQuery]) {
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
      label: old?.label ?? '',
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return UnsavedChangesGuard(listenable: Listenable.merge([_street, _apt, _entrance, _floor, _comment]), dirty: () => !_busy && (_street.text != (widget.existing?.street ?? '') || _apt.text != (widget.existing?.apartment ?? '') || _entrance.text != (widget.existing?.entrance ?? '') || _floor.text != (widget.existing?.floor ?? '') || _comment.text != (widget.existing?.comment ?? '')), child: Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              final u = context.hpx;
              return Column(
                children: [
                  _header(s),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(0, u(8), 0, u(32)),
                      children: [
                        _mapArea(s),
                        SizedBox(height: u(36)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: u(37)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              addressFieldLabel(context, Icons.location_on_outlined, s['addressStreetLabel']),
                              SizedBox(height: u(16)),
                              addressField(context,
                                key: const Key('address-street'), controller: _street, limit: 200,
                                errorText: _streetMissing ? s['streetRequired'] : null,
                                onChanged: (v) {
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
                                },
                              ),
                              SizedBox(height: u(30)),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: addressMiniField(context, u, icon: Icons.apartment_rounded, label: s['apartment'], fieldKey: const Key('address-apartment'), controller: _apt, limit: 20)),
                                  SizedBox(width: u(18)),
                                  Expanded(child: addressMiniField(context, u, icon: Icons.door_front_door_outlined, label: s['coEntrance'], fieldKey: const Key('address-entrance'), controller: _entrance, limit: 20)),
                                  SizedBox(width: u(18)),
                                  Expanded(child: addressMiniField(context, u, icon: Icons.layers_outlined, label: s['coFloor'], fieldKey: const Key('address-floor'), controller: _floor, limit: 20)),
                                ],
                              ),
                              SizedBox(height: u(30)),
                              Row(
                                children: [
                                  Icon(Icons.chat_bubble_outline_rounded, size: u(38), color: c.accent),
                                  SizedBox(width: u(14)),
                                  Flexible(
                                    child: Text(
                                      '${s['coAddressComment']} ${s['coOptional']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: zHomeText(size: u(29), weight: FontWeight.w700, color: c.ink),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: u(16)),
                              addressField(context, key: const Key('address-comment'), controller: _comment, limit: 300),
                              if (_limit) ...[
                                SizedBox(height: u(18)),
                                Text(s['addressLimit'].replaceAll('{n}', '${AddressBook.maxAddresses}'), key: const Key('address-limit'), style: zHomeText(size: u(27), color: refDanger, height: 1.3)),
                              ],
                              if (_failed) ...[
                                SizedBox(height: u(18)),
                                Text(s['addressSaveFailed'], key: const Key('address-save-failed'), style: zHomeText(size: u(27), color: refDanger, height: 1.3)),
                              ],
                              SizedBox(height: u(36)),
                              GradientPill(key: const Key('address-save'), label: s['saveAddress'], busy: _busy, onPressed: _busy ? null : _save),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }),
          );
        }),
      ),
    ));
  }

  Widget _header(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(14), u(14), u(14), u(8)),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: s['detailsBack'],
            child: InkWell(
              key: const Key('checkout-back'),
              customBorder: const CircleBorder(),
              onTap: () => Navigator.of(context).maybePop(),
              child: ConstrainedBox(constraints: const BoxConstraints(minWidth: 48, minHeight: 48), child: SizedBox(width: u(96), height: u(96), child: Icon(Icons.arrow_back_rounded, size: u(54), color: c.accent))),
            ),
          ),
          Expanded(
            child: Text(
              widget.existing == null ? s['addAddress'] : s['editAddress'],
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink, height: 1.15),
            ),
          ),
          SizedBox(width: u(96)),
        ],
      ),
    );
  }

  Widget _mapArea(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final city = _city;
    if (city == null) {
      return Container(
        key: const Key('address-map-placeholder'),
        margin: EdgeInsets.symmetric(horizontal: u(37)),
        height: u(490),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(36))),
        child: _cityFailed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s['coOffline'], textAlign: TextAlign.center, style: zHomeText(size: u(28), color: c.hint)),
                  TextButton(key: const Key('address-city-retry'), onPressed: _loadCity, child: Text(s['coRetry'])),
                ],
              )
            : Text(s['coMapLoading'], style: zHomeText(size: u(28), color: c.hint)),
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
                  color: c.card,
                  elevation: 3,
                  borderRadius: BorderRadius.circular(u(48)),
                  child: TextField(
                    key: const Key('address-map-search'),
                    controller: _searchQuery,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    style: zHomeText(size: u(29), color: c.ink),
                    decoration: InputDecoration(
                      hintText: s['addressSearchHint'],
                      hintStyle: zHomeText(size: u(29), color: c.ink),
                      prefixIcon: Icon(Icons.search_rounded, size: u(40), color: c.accent),
                      border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false,
                      contentPadding: EdgeInsets.symmetric(vertical: u(22)),
                    ),
                  ),
                ),
                if (_results.isNotEmpty) ...[
                  SizedBox(height: u(12)),
                  Material(
                    color: c.card,
                    elevation: 3,
                    borderRadius: BorderRadius.circular(u(28)),
                    child: Column(
                      children: [
                        for (var i = 0; i < _results.length; i++) ...[
                          if (i > 0) Divider(height: 1, indent: u(24), endIndent: u(24), color: c.cardBorder),
                          InkWell(
                            key: Key('address-search-result-$i'),
                            borderRadius: BorderRadius.circular(u(20)),
                            onTap: () => _applyPlace(_results[i]),
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(18)),
                              child: Row(
                                children: [
                                  Icon(Icons.location_on_outlined, size: u(36), color: c.accent),
                                  SizedBox(width: u(16)),
                                  Expanded(child: Text(_results[i].label, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(27), color: c.ink, height: 1.25))),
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
