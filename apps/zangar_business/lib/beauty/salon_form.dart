import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

class SalonForm extends StatefulWidget {
  const SalonForm({super.key, required this.salon, required this.hours, required this.save, this.logo});
  final Widget? logo;
  final Salon salon;
  final Widget hours;
  final Future<void> Function(String name, String? address) save;

  @override
  State<SalonForm> createState() => _SalonFormState();
}

class _SalonFormState extends State<SalonForm> {
  late final _name = TextEditingController(text: widget.salon.name);
  late final _address = TextEditingController(text: widget.salon.address);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final address = _address.text.trim();
    await widget.save(_name.text.trim(), address.isEmpty ? null : address);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return Column(children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.salon.suspended) ...[BizNote(s['suspended'], warning: true, icon: Icons.block), const SizedBox(height: 10)],
            if (widget.logo != null) ...[widget.logo!, const SizedBox(height: 10)],
            SalonLabeled(
              s['name'],
              TextField(
                key: const Key('salon-name'),
                controller: _name,
                maxLength: 120,
                decoration: const InputDecoration(counterText: ''),
                onChanged: (_) => setState(() {}),
              ),
            ),
            ZV31ListRow(icon: ZV31Glyph.mapPin, title: s['city'], subtitle: cityName(s, widget.salon.city), showChevron: false),
            SalonLabeled(
              s['address'],
              TextField(
                key: const Key('salon-address'),
                controller: _address,
                maxLength: 240,
                decoration: const InputDecoration(counterText: ''),
              ),
            ),
            const SizedBox(height: 10),
            widget.hours,
          ]),
        ),
      ),
      SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('save-salon'),
              onPressed: _busy || _name.text.trim().isEmpty ? null : _submit,
              child: Text(s['save']),
            ),
          ),
        ),
      ),
    ]);
  }
}
