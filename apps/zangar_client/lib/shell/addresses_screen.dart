import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../checkout/address_map.dart';
import '../checkout/scope.dart';
import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/components.dart';
import '../ui/strings.dart';
import 'address_book.dart';
import 'address_form_parts.dart';
import 'address_form_screen.dart';
import 'address_menu.dart';
import 'scope.dart';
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
              AddressMenu(a, onEdit: () => _openForm(context, a), onDelete: () => _delete(context, a)),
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
      overlay: const MapPinWithRadius(big: false),
    );
  }
}
