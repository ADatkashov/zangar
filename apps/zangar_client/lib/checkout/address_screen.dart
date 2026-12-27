import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/address_book.dart';
import '../ui/strings.dart';
import 'address_map.dart';
import 'checkout_api.dart';
import 'checkout_common.dart';
import 'checkout_controller.dart';
import 'checkout_routes.dart';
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
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _AddressSheet(controller: _c, map: _map, lang: Strings.of(context).lang),
    );
    _apt.text = _c.apartment;
    _entrance.text = _c.entrance;
    _floor.text = _c.floor;
    _comment.text = _c.addressComment;
  }

  void _next() {
    if (!_c.tryAddress()) {
      ZHaptics.error();
      return;
    }
    _c.clearSubmitError();
    Navigator.of(context).push(MaterialPageRoute<void>(settings: const RouteSettings(name: checkoutConfirmRoute), builder: (_) => CheckoutConfirmScreen(controller: _c)));
  }

  Widget _mapArea(Strings s, ZHomeColors colors, double Function(double) u) {
    final c = _c;
    final city = c.city;
    if (city == null) {
      return Container(
        key: const Key('map-placeholder'),
        margin: EdgeInsets.symmetric(horizontal: u(37)),
        height: u(346),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colors.tile, borderRadius: BorderRadius.circular(u(36))),
        child: c.cityState == LoadState.failed
            ? Column(mainAxisSize: MainAxisSize.min, children: [Text(s['coOffline'], textAlign: TextAlign.center), TextButton(onPressed: c.retryCity, child: Text(s['coRetry']))])
            : Text(s['coMapLoading']),
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pin = u(64);
    return Listener(
      onPointerDown: (_) => setState(() => _touchingMap = true),
      onPointerUp: (_) => setState(() => _touchingMap = false),
      onPointerCancel: (_) => setState(() => _touchingMap = false),
      child: ZMapFrame(
        locateLabel: s['coLocate'],
        locating: c.locating,
        onLocate: _locate,
        map: CheckoutScope.of(context).mapBuilder(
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
        overlay: IgnorePointer(child: Align(child: Padding(padding: EdgeInsets.only(bottom: pin), child: const ZMapPin()))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final u = context.hpx;
        final colors = ZHomeColors.of(context);
        final problem = _c.showErrors ? _c.addressProblem : null;
        final saved = _c.alreadySaved;
        return CheckoutStepFrame(
          pageKey: const Key('checkout-address'),
          step: 2,
          physics: _touchingMap ? const NeverScrollableScrollPhysics() : null,
          bar: ZCheckoutBar(label: s['coNext'], onPressed: _next),
          children: [
            ZCheckoutSectionTitle(top: 22, s['coAddressTitle']),
            _mapArea(s, colors, u),
            SizedBox(height: u(24)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: u(37)),
              child: ZPickerField(
                key: const Key('checkout-address-field'),
                icon: Icons.location_on_outlined,
                text: _c.street.trim().isEmpty ? s['coAddressPlaceholder'] : _c.street,
                placeholder: _c.street.trim().isEmpty,
                onTap: _search,
                errorText: problem == null ? null : s[problem],
              ),
            ),
            switch (_c.place) {
              PlaceState.resolving => CheckoutNote(s['coResolving'], error: false),
              PlaceState.notFound => CheckoutNote(s['coAddressNotFound'], error: false),
              PlaceState.failed => CheckoutNote(s['coSearchFailed'], error: false),
              _ => const SizedBox.shrink(),
            },
            if (_c.hasPoint && _c.city != null && !_c.city!.contains(_c.latitude!, _c.longitude!)) CheckoutNote(s['coAddressOutside']),
            ZCheckoutSectionTitle(top: 22, s['coEntranceFloorApt']),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: u(37)),
              child: _BorderlessFields(
                child: Row(children: [
                  Expanded(child: ZMiniField(icon: Icons.door_front_door_outlined, controller: _entrance, label: s['coEntrance'], onChanged: _c.setEntrance)),
                  SizedBox(width: u(16)),
                  Expanded(child: ZMiniField(icon: Icons.stairs_rounded, controller: _floor, label: s['coFloor'], onChanged: _c.setFloor)),
                  SizedBox(width: u(16)),
                  Expanded(child: ZMiniField(icon: Icons.apartment_outlined, controller: _apt, label: s['coApartment'], onChanged: _c.setApartment)),
                ]),
              ),
            ),
            SizedBox(height: u(24)),
            _BorderlessFields(child: ZCommentField(icon: Icons.chat_bubble_outline_rounded, title: s['coAddressComment'], hint: s['coAddressCommentHint'], controller: _comment, onChanged: _c.setAddressComment)),
            SizedBox(height: u(34)),
            ZCheckoutCard(children: [
              ZSwitchRow(
                key: const Key('save-address-row'),
                icon: Icons.home_outlined,
                title: s['coSaveAddress'],
                subtitle: saved != null ? s['coAlreadySaved'] : s['coSaveAddressSub'],
                value: saved != null || _c.saveAddress,
                onChanged: saved != null ? null : _c.setSaveAddress,
              ),
            ]),
          ],
        );
      },
    );
  }
}

/// The shared mini/comment fields draw their own pill card and set `border: none`, but the app
/// theme's enabled border still outlines the inner text field; neutralize it locally so the
/// fields render as the reference's single pills.
class _BorderlessFields extends StatelessWidget {
  const _BorderlessFields({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(
          inputDecorationTheme: const InputDecorationTheme(
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
          ),
        ),
        child: child,
      );
}

/// Search and saved addresses. Picking one fills the address (and the point, when it has one) and moves the map there.
class _AddressSheet extends StatefulWidget {
  const _AddressSheet({required this.controller, required this.map, required this.lang});
  final CheckoutController controller;
  final AddressMapController map;
  final String lang;

  @override
  State<_AddressSheet> createState() => _AddressSheetState();
}

class _AddressSheetState extends State<_AddressSheet> {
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
    Navigator.of(context).pop();
  }

  void _pickSaved(SavedAddress a) {
    widget.controller.chooseSaved(a);
    if (a.latitude != null && a.longitude != null) widget.map.moveTo(a.latitude!, a.longitude!);
    Navigator.of(context).pop();
  }

  void _manual(String q) {
    widget.controller.typeStreet(q.trim());
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final q = _q.text.trim();
    final saved = widget.controller.addresses.items;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
          child: TextField(
            key: const Key('address-search'),
            controller: _q,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _changed,
            onSubmitted: (v) => v.trim().isEmpty ? null : _manual(v),
            decoration: InputDecoration(hintText: s['coSearchHint'], prefixIcon: const Icon(Icons.search_rounded)),
          ),
        ),
        Flexible(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: ZSpace.md), children: [
            if (q.length < 3 && saved.isNotEmpty) ...[
              Padding(padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0), child: Text(s['coSavedAddresses'], style: t.titleSmall)),
              for (final a in saved)
                ListTile(
                  key: ValueKey('saved-${a.id}'),
                  leading: const Icon(Icons.bookmark_border_rounded),
                  title: Text(a.label.isEmpty ? a.street : a.label),
                  subtitle: Text([a.street, if (a.apartment.isNotEmpty) a.apartment].join(', ')),
                  onTap: () => _pickSaved(a),
                ),
            ],
            if (q.length >= 3) ...[
              if (_state == LoadState.loading) const Padding(padding: EdgeInsets.all(ZSpace.md), child: Center(child: CircularProgressIndicator())),
              if (_state == LoadState.failed) Padding(padding: const EdgeInsets.all(ZSpace.md), child: Text(s['coSearchFailed'], key: const Key('search-failed'))),
              if (_state == LoadState.ready && _results.isEmpty) Padding(padding: const EdgeInsets.all(ZSpace.md), child: Text(s['coSearchNothing'], key: const Key('search-empty'))),
              for (var i = 0; i < _results.length; i++)
                ListTile(key: Key('result-$i'), leading: const Icon(Icons.location_on_outlined), title: Text(_results[i].label), onTap: () => _pickPlace(_results[i])),
              ListTile(key: const Key('use-manual'), leading: const Icon(Icons.edit_location_alt_outlined), title: Text(s['coUseManual'].replaceAll('{q}', q)), onTap: () => _manual(q)),
            ],
          ]),
        ),
      ]),
    );
  }
}
