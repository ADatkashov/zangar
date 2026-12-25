import 'package:material_ui/material_ui.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/address_map.dart';
import '../checkout/checkout_api.dart' show GeoCity, GeoPlace;
import '../checkout/scope.dart';
import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/components.dart';
import '../ui/strings.dart';
import 'address_book.dart';
import 'scope.dart';
import '../ui/unsaved_guard.dart';

/// Saved addresses of the account (refs 19/33): label cards, a map preview of the address
/// with a point, and a map-first add/edit form. The server (`/api/v1/me/addresses`) is the
/// source of truth; this phone keeps a cache. There is no primary-address concept in the
/// contract, so the reference's selected-primary state and toggle are not faked.
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});
  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  final _previewMap = AddressMapController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShellScope.of(context).addresses.sync();
    });
  }

  @override
  void dispose() {
    _previewMap.dispose();
    super.dispose();
  }

  Future<void> _openForm(BuildContext context, [SavedAddress? existing]) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AddressFormScreen(book: ShellScope.of(context).addresses, existing: existing)));
  }

  Future<void> _delete(BuildContext context, SavedAddress a) async {
    final book = ShellScope.of(context).addresses;
    final messenger = ScaffoldMessenger.of(context);
    final s = Strings.of(context);
    if (!await book.remove(a.id)) messenger.showSnackBar(SnackBar(content: Text(s['addressDeleteFailed'])));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final book = ShellScope.of(context).addresses;
    return Scaffold(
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
                  ZCheckoutHeader(title: s['myAddresses'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: book,
                      builder: (context, _) => ListView(
                        key: const Key('addresses'),
                        padding: EdgeInsets.fromLTRB(0, u(16), 0, u(32)),
                        children: [
                          if (book.syncFailed)
                            Padding(
                              padding: EdgeInsets.fromLTRB(u(37), 0, u(37), u(20)),
                              child: Text(s['addressSyncFailed'], key: const Key('addresses-sync-failed'), style: zHomeText(size: u(26), color: c.hint, height: 1.35)),
                            ),
                          if (book.items.isEmpty && !book.syncing)
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: u(37)),
                              child: StateMessage(key: const Key('addresses-empty'), icon: Icons.location_off_outlined, title: s['noAddressesTitle'], body: s['noAddressesBody']),
                            ),
                          for (final a in book.items) ...[
                            Padding(padding: EdgeInsets.symmetric(horizontal: u(37)), child: _addressCard(context, a)),
                            SizedBox(height: u(24)),
                          ],
                          if (_previewAddress(book) case final a?) ...[
                            _mapPreview(context, a),
                            SizedBox(height: u(24)),
                          ],
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: u(37)),
                            child: Container(
                              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(32)), border: Border.all(color: c.cardBorder)),
                              child: InkWell(
                                key: const Key('address-pick-on-map'),
                                borderRadius: BorderRadius.circular(u(32)),
                                onTap: () => _openForm(context),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(28)),
                                  child: Row(
                                    children: [
                                      Icon(Icons.location_on_outlined, size: u(48), color: c.accent),
                                      SizedBox(width: u(20)),
                                      Expanded(child: Text(s['addressPickOnMap'], style: zHomeText(size: u(30), weight: FontWeight.w500, color: c.ink))),
                                      Icon(Icons.chevron_right_rounded, size: u(40), color: c.hint),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: u(28)),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: u(37)),
                            child: Text(s['addressesLocal'], style: zHomeText(size: u(25), color: c.hint, height: 1.35)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (book.items.length < AddressBook.maxAddresses)
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                        child: GradientPill(key: const Key('add-address'), label: s['addAddress'], icon: Icons.add_rounded, onPressed: () => _openForm(context)),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                ],
              );
            }),
          );
        }),
      ),
    );
  }

  SavedAddress? _previewAddress(AddressBook book) {
    for (final a in book.items) {
      if (a.latitude != null && a.longitude != null) return a;
    }
    return null;
  }

  /// Label-kind glyph (ref 19: home / building / briefcase). The label is free text, so the
  /// kind is matched by keywords; anything unrecognized keeps the pin.
  IconData _kindIcon(String label) {
    final t = label.toLowerCase();
    if (t.contains('работ') || t.contains('work') || t.contains('офис') || t.contains('office') || t.contains('кеңсе') || t.contains('жұмыс')) {
      return Icons.work_outline_rounded;
    }
    if (t.contains('родит') || t.contains('parent') || t.contains('ата-ана')) return Icons.apartment_rounded;
    if (t.contains('дом') || t.contains('home') || t.contains('үй')) return Icons.home_outlined;
    return Icons.location_on_outlined;
  }

  Widget _addressCard(BuildContext context, SavedAddress a) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final s = Strings.of(context);
    final subtitle = [
      if (a.label.isNotEmpty) a.street,
      if (a.apartment.isNotEmpty) '${s['apartmentShort']} ${a.apartment}',
    ].join(', ');
    final title = a.label.isNotEmpty ? a.label : a.street;
    final maps = MapStrings.of(context);
    final to = MapDestination.tryParse(a.latitude, a.longitude);
    final fullAddress = [a.street, if (a.apartment.isNotEmpty) '${s['apartmentShort']} ${a.apartment}'].join(', ');
    void open(MapAction action) => openInMaps(context, action: action, destination: to, address: fullAddress);
    return Container(
      key: Key('address-${a.id}'),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(32)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(u(32)),
        onTap: () => _openForm(context, a),
        child: Padding(
          padding: EdgeInsets.all(u(30)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(_kindIcon(a.label), size: u(56), color: c.icon),
              SizedBox(width: u(24)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                    if (subtitle.isNotEmpty) ...[
                      SizedBox(height: u(4)),
                      Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint, height: 1.3)),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                key: Key('address-menu-${a.id}'),
                icon: Icon(Icons.more_horiz_rounded, size: u(44), color: c.hint),
                onSelected: (value) {
                  if (value == 'map') {
                    open(MapAction.show);
                  } else if (value == 'route') {
                    open(MapAction.route);
                  } else if (value == 'edit') {
                    _openForm(context, a);
                  } else if (value == 'delete') {
                    _delete(context, a);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(key: Key('address-map-${a.id}'), value: 'map', child: Text(maps['showOnMap'])),
                  if (to != null) PopupMenuItem(key: Key('address-route-${a.id}'), value: 'route', child: Text(maps['buildRoute'])),
                  PopupMenuItem(key: Key('address-edit-${a.id}'), value: 'edit', child: Text(s['editAddress'])),
                  PopupMenuItem(key: Key('address-delete-${a.id}'), value: 'delete', child: Text(s['delete'])),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mapPreview(BuildContext context, SavedAddress a) {
    final scope = CheckoutScope.of(context);
    final lat = a.latitude!;
    final lon = a.longitude!;
    return ZMapFrame(
      heightUnits: 360,
      locateLabel: Strings.of(context)['coLocate'],
      onLocate: () => _previewMap.moveTo(lat, lon),
      map: scope.mapBuilder(
        context,
        controller: _previewMap,
        initialLat: lat,
        initialLon: lon,
        initialZoom: 15,
        dark: Theme.of(context).brightness == Brightness.dark,
        onCenter: (_, _, _) {},
      ),
      overlay: const _MapPinWithRadius(big: false),
    );
  }
}

/// Center pin with the translucent radius circle of refs 19/33 (the real map renders under it).
class _MapPinWithRadius extends StatelessWidget {
  const _MapPinWithRadius({this.big = true});

  final bool big;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return IgnorePointer(
      child: Align(
        child: Stack(
          alignment: Alignment.center,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final diameter = box.maxHeight * (big ? 0.45 : 0.72);
                return Container(
                  width: diameter,
                  height: diameter,
                  decoration: BoxDecoration(
                    color: c.accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: c.accent.withValues(alpha: 0.35), width: 1.4),
                  ),
                );
              },
            ),
            Padding(padding: EdgeInsets.only(bottom: u(64)), child: const ZMapPin()),
          ],
        ),
      ),
    );
  }
}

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
  bool _busy = false;
  List<GeoPlace> _results = const [];
  int _searchStamp = 0;
  int _reverseStamp = 0;

  bool _cityLoadStarted = false;

  @override
  void initState() {
    super.initState();
    _pointLat = widget.existing?.latitude;
    _pointLon = widget.existing?.longitude;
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
    final slug = ShellScope.of(context).home.data?.city.slug ?? 'almaty';
    final api = CheckoutScope.of(context).api;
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
    if (r == AddressSave.saved || r == AddressSave.limit) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _failed = true;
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
                              _fieldLabel(Icons.location_on_outlined, s['addressStreetLabel']),
                              SizedBox(height: u(16)),
                              _field(
                                key: const Key('address-street'),
                                controller: _street,
                                errorText: _streetMissing ? s['streetRequired'] : null,
                                onChanged: (v) {
                                  if (v != _programmaticStreet) _streetEdited = true;
                                  if (_streetMissing) setState(() => _streetMissing = false);
                                },
                              ),
                              SizedBox(height: u(30)),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _miniField(u, icon: Icons.apartment_rounded, label: s['apartment'], fieldKey: const Key('address-apartment'), controller: _apt)),
                                  SizedBox(width: u(18)),
                                  Expanded(child: _miniField(u, icon: Icons.door_front_door_outlined, label: s['coEntrance'], fieldKey: const Key('address-entrance'), controller: _entrance)),
                                  SizedBox(width: u(18)),
                                  Expanded(child: _miniField(u, icon: Icons.layers_outlined, label: s['coFloor'], fieldKey: const Key('address-floor'), controller: _floor)),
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
                              _field(key: const Key('address-comment'), controller: _comment),
                              if (_failed) ...[
                                SizedBox(height: u(18)),
                                Text(s['addressSaveFailed'], key: const Key('address-save-failed'), style: zHomeText(size: u(27), color: const Color(0xFFD92D20), height: 1.3)),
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
          const _MapPinWithRadius(),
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

  Widget _fieldLabel(IconData icon, String label) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Row(
      children: [
        Icon(icon, size: u(38), color: c.accent),
        SizedBox(width: u(14)),
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(29), weight: FontWeight.w700, color: c.ink))),
      ],
    );
  }

  Widget _miniField(double Function(double) u, {required IconData icon, required String label, required Key fieldKey, required TextEditingController controller}) {
    final c = ZHomeColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: u(36), color: c.accent),
            SizedBox(width: u(10)),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(27), weight: FontWeight.w700, color: c.ink))),
          ],
        ),
        SizedBox(height: u(14)),
        _field(key: fieldKey, controller: controller),
      ],
    );
  }

  Widget _field({required Key key, required TextEditingController controller, String? errorText, ValueChanged<String>? onChanged}) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return TextField(
      key: key,
      controller: controller,
      onChanged: onChanged,
      style: zHomeText(size: u(30), color: c.ink, height: 1.25),
      decoration: InputDecoration(
        filled: true,
        fillColor: c.card,
        errorText: errorText,
        errorStyle: zHomeText(size: u(25), color: const Color(0xFFD92D20)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)), borderSide: BorderSide(color: c.cardBorder, width: 1.2)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)), borderSide: BorderSide(color: c.cardBorder, width: 1.2)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)), borderSide: BorderSide(color: c.accent, width: 1.6)),
        contentPadding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(20)),
      ),
    );
  }
}
