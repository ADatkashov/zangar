import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../ui/strings.dart';
import 'address_book.dart';

/// The menu of a saved address (external navigator, edit, delete) behind the row chevron of 127:104305. Tapping the
/// rest of the row opens the form.
class AddressMenu extends StatelessWidget {
  const AddressMenu(this.address, {super.key, required this.onEdit, required this.onDelete});

  final SavedAddress address;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final a = address;
    final s = Strings.of(context);
    final maps = MapStrings.of(context);
    final to = MapDestination.tryParse(a.latitude, a.longitude);
    void open(MapAction action) => openInMaps(
          context,
          action: action,
          destination: to,
          address: [a.street, if (a.apartment.isNotEmpty) '${s['apartmentShort']} ${a.apartment}'].join(', '),
        );
    return PopupMenuButton<VoidCallback>(
      key: Key('address-menu-${a.id}'),
      icon: ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: ZV31.of(context).inkMuted),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(key: Key('address-map-${a.id}'), value: () => open(MapAction.show), child: Text(maps['showOnMap'])),
        if (to != null) PopupMenuItem(key: Key('address-route-${a.id}'), value: () => open(MapAction.route), child: Text(maps['buildRoute'])),
        PopupMenuItem(key: Key('address-edit-${a.id}'), value: onEdit, child: Text(s['editAddress'])),
        PopupMenuItem(key: Key('address-delete-${a.id}'), value: onDelete, child: Text(s['delete'])),
      ],
    );
  }
}
