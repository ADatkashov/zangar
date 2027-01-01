import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../ui/components.dart';
import '../ui/strings.dart';
import 'address_book.dart';
import 'address_form_screen.dart';
import 'address_menu.dart';
import 'scope.dart';
/// Saved addresses of the account (V3.1 127:104305). The server (`/api/v1/me/addresses`) is the source of truth;
/// this phone keeps a cache. There is no primary address in the contract, so none is marked.
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});
  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShellScope.of(context).addresses.sync();
    });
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
    final book = ShellScope.of(context).addresses;
    return ListenableBuilder(
      listenable: book,
      builder: (context, _) => AccountPage(
        title: s['myAddresses'],
        backLabel: s['detailsBack'],
        listKey: const Key('addresses'),
        footer: book.items.length < AddressBook.maxAddresses
            ? FilledButton(key: const Key('add-address'), onPressed: () => _openForm(context), child: Text(s['addAddress']))
            : null,
        children: [
          if (book.syncFailed) Text(s['addressSyncFailed'], key: const Key('addresses-sync-failed')),
          if (book.items.isEmpty && !book.syncing)
            StateMessage(key: const Key('addresses-empty'), icon: Icons.location_off_outlined, title: s['noAddressesTitle'], body: s['noAddressesBody']),
          if (book.items.isNotEmpty) AccountCard(children: [for (final a in book.items) _row(context, a)]),
          const SizedBox(height: 10),
          AccountTheme(
            builder: (context) => Text(
              s['addressesLocal'].replaceAll('{max}', '${AddressBook.maxAddresses}'),
              style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
            ),
          ),
        ],
      ),
    );
  }

  /// Label-kind glyph (127:104305: a house, a building for work). The label is free text, so the
  /// kind is matched by keywords; anything unrecognized keeps the pin.
  IconData _kindIcon(String label) {
    final t = label.toLowerCase();
    if (t.contains('работ') || t.contains('work') || t.contains('офис') || t.contains('office') || t.contains('кеңсе') || t.contains('жұмыс')) {
      return Icons.business_outlined;
    }
    if (t.contains('родит') || t.contains('parent') || t.contains('ата-ана')) return Icons.apartment_rounded;
    if (t.contains('дом') || t.contains('home') || t.contains('үй')) return Icons.home_outlined;
    return Icons.location_on_outlined;
  }

  Widget _row(BuildContext context, SavedAddress a) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        final s = Strings.of(context);
        final subtitle = [
          if (a.label.isNotEmpty) a.street,
          if (a.apartment.isNotEmpty) '${s['apartmentShort']} ${a.apartment}',
        ].join(', ');
        return InkWell(
          key: Key('address-${a.id}'),
          onTap: () => _openForm(context, a),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
            child: Row(children: [
              AccountGlyph(icon: _kindIcon(a.label), color: z.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.label.isNotEmpty ? a.label : a.street, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                  if (subtitle.isNotEmpty) Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ]),
              ),
              AddressMenu(a, onEdit: () => _openForm(context, a), onDelete: () => _delete(context, a)),
            ]),
          ),
        );
      });
}
