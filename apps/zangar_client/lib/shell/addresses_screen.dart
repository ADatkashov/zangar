import 'package:material_ui/material_ui.dart';

import '../ui/components.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import 'address_book.dart';
import 'scope.dart';

/// Saved addresses of the account (stored on the server, cached on this phone). Used as shortcuts when placing an order.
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

  Future<void> _edit(BuildContext context, [SavedAddress? a]) async {
    final book = ShellScope.of(context).addresses;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddressForm(book: book, existing: a),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final book = ShellScope.of(context).addresses;
    return Scaffold(
      appBar: AppBar(title: Text(s['myAddresses'])),
      body: ListenableBuilder(
        listenable: book,
        builder: (context, _) => ListView(
          key: const Key('addresses'),
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.xl),
          children: [
            if (book.syncFailed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(s['addressSyncFailed'], key: const Key('addresses-sync-failed'), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
              ),
            if (book.items.isEmpty && !book.syncing)
              StateMessage(key: const Key('addresses-empty'), icon: Icons.location_off_outlined, title: s['noAddressesTitle'], body: s['noAddressesBody']),
            for (final a in book.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ZCard(
                  key: Key('address-${a.id}'),
                  onTap: () => _edit(context, a),
                  child: Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: z.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                      child: Icon(Icons.location_on_outlined, color: z.primary),
                    ),
                    const SizedBox(width: ZSpace.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (a.label.isNotEmpty) Text(a.label, style: Theme.of(context).textTheme.titleMedium),
                        Text([a.street, if (a.apartment.isNotEmpty) '${s['apartment']} ${a.apartment}'].join(', ')),
                      ]),
                    ),
                    IconButton(
                      key: Key('address-delete-${a.id}'),
                      tooltip: s['delete'],
                      constraints: const BoxConstraints(minWidth: ZSpace.minTarget, minHeight: ZSpace.minTarget),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        if (!await book.remove(a.id)) messenger.showSnackBar(SnackBar(content: Text(s['addressDeleteFailed'])));
                      },
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: ZSpace.sm),
            Text(s['addressesLocal'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
          ],
        ),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: book,
        builder: (context, _) => book.items.length >= AddressBook.maxAddresses
            ? const SizedBox.shrink()
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(ZSpace.md),
                  child: FilledButton.icon(key: const Key('add-address'), onPressed: () => _edit(context), icon: const Icon(Icons.add), label: Text(s['addAddress'])),
                ),
              ),
      ),
    );
  }
}

class _AddressForm extends StatefulWidget {
  const _AddressForm({required this.book, this.existing});
  final AddressBook book;
  final SavedAddress? existing;

  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  late final _label = TextEditingController(text: widget.existing?.label ?? '');
  late final _street = TextEditingController(text: widget.existing?.street ?? '');
  late final _apt = TextEditingController(text: widget.existing?.apartment ?? '');
  bool _streetMissing = false;
  bool _failed = false;

  @override
  void dispose() {
    _label.dispose();
    _street.dispose();
    _apt.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_street.text.trim().isEmpty) {
      setState(() => _streetMissing = true);
      return;
    }
    setState(() => _failed = false);
    final old = widget.existing;
    // A label-only edit keeps the point and details; a changed street invalidates the point (it would no longer match).
    final sameStreet = old != null && old.street.trim() == _street.text.trim();
    final r = await widget.book.save(
      id: old?.id,
      label: _label.text,
      street: _street.text,
      apartment: _apt.text,
      latitude: sameStreet ? old.latitude : null,
      longitude: sameStreet ? old.longitude : null,
      entrance: old?.entrance ?? '',
      floor: old?.floor ?? '',
      comment: old?.comment ?? '',
    );
    if (!mounted) return;
    if (r == AddressSave.saved || r == AddressSave.limit) {
      Navigator.of(context).pop();
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.existing == null ? s['addAddress'] : s['editAddress'], style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: ZSpace.md),
          TextField(key: const Key('address-label'), controller: _label, textInputAction: TextInputAction.next, decoration: InputDecoration(labelText: s['addressLabel'])),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('address-street'),
            controller: _street,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _streetMissing ? setState(() => _streetMissing = false) : null,
            decoration: InputDecoration(labelText: s['street'], helperText: s['city'], errorText: _streetMissing ? s['streetRequired'] : null),
          ),
          const SizedBox(height: ZSpace.md),
          TextField(key: const Key('address-apartment'), controller: _apt, decoration: InputDecoration(labelText: s['apartment'])),
          const SizedBox(height: ZSpace.lg),
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: Text(s['addressSaveFailed'], key: const Key('address-save-failed'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          FilledButton(key: const Key('address-save'), onPressed: _save, child: Text(s['save'])),
        ]),
      ),
    );
  }
}
