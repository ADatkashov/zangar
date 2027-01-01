import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/address_book.dart';
import '../ui/strings.dart';
import 'address_map.dart';
import 'checkout_api.dart';
import 'checkout_controller.dart';
import 'checkout_routes.dart';
import 'checkout_widgets.dart';
import 'confirm_screen.dart' show CheckoutConfirmScreen;
import 'scope.dart';

export 'checkout_routes.dart' show checkoutAddressRoute;

/// Step 3: where the work is done. A real map (the pin stays in the centre, the user pans), search, saved addresses, manual entry.
class CheckoutAddressScreen extends StatefulWidget {
  const CheckoutAddressScreen({super.key, required this.controller});
  final CheckoutController controller;

  @override
  State<CheckoutAddressScreen> createState() => _CheckoutAddressScreenState();
}

class _CheckoutAddressScreenState extends State<CheckoutAddressScreen> {
  final _map = AddressMapController();
  late final _apt = TextEditingController(text: widget.controller.apartment);
  late final _entrance = TextEditingController(text: widget.controller.entrance);
  late final _floor = TextEditingController(text: widget.controller.floor);
  late final _comment = TextEditingController(text: widget.controller.addressComment);
  bool _touchingMap = false;

  CheckoutController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_notice);
  }

  @override
  void dispose() {
    _c.removeListener(_notice);
    _map.dispose();
    for (final t in [_apt, _entrance, _floor, _comment]) {
      t.dispose();
    }
    super.dispose();
  }

  void _notice() {
    final n = _c.takeNotice();
    if (n != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)[n])));
  }

  Future<void> _locate() async {
    final r = await _c.locate();
    if (r != null) _map.moveTo(r.latitude!, r.longitude!);
  }

  Future<void> _search() async {
    final result = await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => _AddressSearchScreen(controller: _c, map: _map, lang: Strings.of(context).lang)));
    if (!mounted) return;
    _apt.text = _c.apartment;
    _entrance.text = _c.entrance;
    _floor.text = _c.floor;
    _comment.text = _c.addressComment;
    if (result == true) await _locate();
  }

  void _next() {
    if (!_c.tryAddress()) {
      ZHaptics.error();
      return;
    }
    _c.clearSubmitError();
    Navigator.of(context).push(MaterialPageRoute<void>(settings: const RouteSettings(name: checkoutConfirmRoute), builder: (_) => CheckoutConfirmScreen(controller: _c)));
  }

  Widget _mapArea(Strings s, ZV31 z) {
    final c = _c;
    final city = c.city;
    if (city == null) {
      return Container(
        key: const Key('map-placeholder'),
        height: 300,
        color: z.surfaceAlt,
        alignment: Alignment.center,
        child: c.cityState == LoadState.failed
            ? Column(mainAxisSize: MainAxisSize.min, children: [Text(s['coOffline'], textAlign: TextAlign.center), TextButton(onPressed: c.retryCity, child: Text(s['coRetry']))])
            : Text(s['coMapLoading']),
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Listener(
      onPointerDown: (_) => setState(() => _touchingMap = true),
      onPointerUp: (_) => setState(() => _touchingMap = false),
      onPointerCancel: (_) => setState(() => _touchingMap = false),
      child: SizedBox(
        height: 300,
        child: Stack(fit: StackFit.expand, children: [
          CheckoutScope.of(context).mapBuilder(
            context,
            controller: _map,
            initialLat: c.latitude ?? city.centerLatitude,
            initialLon: c.longitude ?? city.centerLongitude,
            initialZoom: c.hasPoint ? 17 : 12.5,
            dark: dark,
            onCenter: (lat, lon, byUser) {
              if (byUser) c.mapMoved(lat, lon);
            },
          ),
          // The centre of the pin is the centre of the map; the bubble under it names the point.
          IgnorePointer(
            child: Center(
              child: Container(
                width: 92,
                height: 92,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: z.primary.withValues(alpha: 0.18), shape: BoxShape.circle),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle, border: Border.all(color: z.surface, width: 3)),
                  child: Center(child: ZV31Icon(ZV31Glyph.mapPin, size: 24, color: z.onPrimary)),
                ),
              ),
            ),
          ),
          if (c.street.trim().isNotEmpty)
            Positioned(
              left: 56,
              right: 56,
              top: 190,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(color: z.surface, borderRadius: BorderRadius.circular(z.radiusFull)),
                      child: Text(c.street.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            right: 12,
            bottom: 12,
            child: IconButton(
              key: const Key('locate-me'),
              tooltip: s['coLocate'],
              style: IconButton.styleFrom(backgroundColor: z.surface, fixedSize: const Size(48, 48)),
              onPressed: c.locating ? null : _locate,
              icon: c.locating ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(Icons.my_location_rounded, color: z.ink),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final z = ZV31.of(context);
        final problem = _c.showErrors ? _c.addressProblem : null;
        final saved = _c.alreadySaved;
        final empty = _c.street.trim().isEmpty;
        final checked = saved != null || _c.saveAddress;
        return CheckoutPage(
          pageKey: const Key('checkout-address'),
          title: s['coAddressTitle'],
          physics: _touchingMap ? const NeverScrollableScrollPhysics() : null,
          bar: CheckoutPriceBar(label: s['coNext'], onPressed: _next),
          top: _mapArea(s, z),
          children: [
            const SizedBox(height: 14),
            Text(s['coStreet'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
            const SizedBox(height: 6),
            MergeSemantics(
              child: Semantics(
                button: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: const Key('checkout-address-field'),
                    onTap: _search,
                    borderRadius: BorderRadius.circular(z.radiusControl),
                    child: Ink(
                      decoration: checkoutBox(z, error: problem != null),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: Row(children: [
                            Expanded(child: Text(empty ? s['coAddressPlaceholder'] : _c.street, style: ZV31Text.body.copyWith(color: empty ? z.inkMuted : z.ink))),
                            ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (problem != null) CheckoutNote(s[problem]),
            switch (_c.place) {
              PlaceState.resolving => CheckoutNote(s['coResolving'], error: false),
              PlaceState.notFound => CheckoutNote(s['coAddressNotFound'], error: false),
              PlaceState.failed => CheckoutNote(s['coSearchFailed'], error: false),
              _ => const SizedBox.shrink(),
            },
            if (_c.hasPoint && _c.city != null && !_c.city!.contains(_c.latitude!, _c.longitude!)) CheckoutNote(s['coAddressOutside']),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: CheckoutField(fieldKey: const Key('address-entrance'), label: s['coEntrance'], controller: _entrance, onChanged: _c.setEntrance)),
              const SizedBox(width: 10),
              Expanded(child: CheckoutField(fieldKey: const Key('address-floor'), label: s['coFloor'], controller: _floor, onChanged: _c.setFloor)),
              const SizedBox(width: 10),
              Expanded(child: CheckoutField(fieldKey: const Key('address-apartment'), label: s['coApartment'], controller: _apt, onChanged: _c.setApartment)),
            ]),
            const SizedBox(height: 10),
            CheckoutField(fieldKey: const Key('address-comment'), label: s['coAddressComment'], hint: s['coAddressCommentHint'], maxLength: 300, controller: _comment, onChanged: _c.setAddressComment),
            const SizedBox(height: 8),
            MergeSemantics(
              key: const Key('save-address-row'),
              child: InkWell(
                onTap: saved != null ? null : () => _c.setSaveAddress(!_c.saveAddress),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Checkbox(value: checked, onChanged: saved != null ? null : (v) => _c.setSaveAddress(v ?? false)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(saved != null ? s['coAlreadySaved'] : s['coSaveAddressSub'], style: ZV31Text.body.copyWith(color: z.ink))),
                  ]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Search and saved addresses. Picking one fills the address (and the point, when it has one) and moves the map there.
class _AddressSearchScreen extends StatefulWidget {
  const _AddressSearchScreen({required this.controller, required this.map, required this.lang});
  final CheckoutController controller;
  final AddressMapController map;
  final String lang;

  @override
  State<_AddressSearchScreen> createState() => _AddressSearchState();
}

class _AddressSearchState extends State<_AddressSearchScreen> {
  late final _q = TextEditingController(text: widget.controller.street);
  Timer? _debounce;
  int _token = 0;
  LoadState _state = LoadState.idle;
  List<GeoPlace> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.length < 3) {
      _token++;
      setState(() {
        _state = LoadState.idle;
        _results = const [];
      });
      return;
    }
    _token++; // an answer still in flight belongs to the old query
    setState(() => _state = LoadState.loading);
    _debounce = Timer(const Duration(milliseconds: 450), () => _run(q));
  }

  Future<void> _run(String q) async {
    final token = ++_token;
    final c = widget.controller;
    try {
      final r = await c.api.searchAddress(q, city: c.offer.city ?? '', lang: widget.lang);
      if (!mounted || token != _token) return;
      setState(() {
        _results = r;
        _state = LoadState.ready;
      });
    } on Object {
      if (!mounted || token != _token) return;
      setState(() => _state = LoadState.failed);
    }
  }

  void _pickPlace(GeoPlace g) {
    widget.controller.choosePlace(g);
    widget.map.moveTo(g.latitude, g.longitude);
    Navigator.of(context).pop(false);
  }

  void _pickSaved(SavedAddress a) {
    widget.controller.chooseSaved(a);
    if (a.latitude != null && a.longitude != null) widget.map.moveTo(a.latitude!, a.longitude!);
    Navigator.of(context).pop(false);
  }

  void _manual(String q) {
    widget.controller.typeStreet(q.trim());
    Navigator.of(context).pop(false);
  }

  Widget _tile(ZV31 z, IconData icon) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
        child: Icon(icon, size: 20, color: z.ink),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final q = _q.text.trim();
    final saved = widget.controller.addresses.items;
    return Scaffold(
      body: Column(children: [
        ZV31AppBar.back(title: s['coAddressTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: TextField(
            key: const Key('address-search'),
            controller: _q,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _changed,
            onSubmitted: (v) => v.trim().isEmpty ? null : _manual(v),
            decoration: InputDecoration(
              hintText: s['coSearchHint'],
              prefixIcon: const Icon(Icons.search_rounded),
              fillColor: z.surfaceAlt,
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(z.radiusControl), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
            if (q.length < 3 && saved.isNotEmpty) ...[
              CheckoutSection(s['coSavedAddresses']),
              for (final a in saved)
                ZV31ListRow(
                  key: ValueKey('saved-${a.id}'),
                  leading: _tile(z, Icons.bookmark_border_rounded),
                  title: a.label.isEmpty ? a.street : a.label,
                  subtitle: [a.street, if (a.apartment.isNotEmpty) a.apartment].join(', '),
                  onTap: () => _pickSaved(a),
                ),
              const Divider(),
            ],
            if (q.length >= 3) ...[
              if (_state == LoadState.loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
              if (_state == LoadState.failed) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(s['coSearchFailed'], key: const Key('search-failed'))),
              if (_state == LoadState.ready && _results.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(s['coSearchNothing'], key: const Key('search-empty'))),
              for (var i = 0; i < _results.length; i++) ZV31ListRow(key: Key('result-$i'), icon: ZV31Glyph.mapPin, title: _results[i].label, onTap: () => _pickPlace(_results[i])),
              ZV31ListRow(key: const Key('use-manual'), leading: _tile(z, Icons.edit_location_alt_outlined), title: s['coUseManual'].replaceAll('{q}', q), onTap: () => _manual(q)),
            ],
            ZV31ListRow(key: const Key('address-my-location'), leading: _tile(z, Icons.my_location_rounded), title: s['coLocate'], onTap: () => Navigator.of(context).pop(true)),
            ZV31ListRow(key: const Key('address-on-map'), icon: ZV31Glyph.mapPin, title: s['coPickOnMap'], onTap: () => Navigator.of(context).pop(false)),
          ]),
        ),
      ]),
    );
  }
}
