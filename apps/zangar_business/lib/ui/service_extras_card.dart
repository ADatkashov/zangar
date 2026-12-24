import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'price_format.dart';
import 'strings.dart';

const maxServiceAddons = 10;

/// Parses the visit-fee field: empty is 0; null means invalid.
int? parseVisitFee(String text) {
  final t = text.trim();
  if (t.isEmpty) return 0;
  final v = int.tryParse(t);
  return v == null || v < 0 || v > 100000000 ? null : v;
}

/// «Дополнительно (по желанию)» (ref 36): the specialist visit with its fee (`visitFee`)
/// and paid add-on options (`addons`, max 10). Add-ons are edited locally and written with
/// `PUT /partner/services/{id}/addons` after the service itself is saved.
class ServiceExtrasCard extends StatefulWidget {
  const ServiceExtrasCard({super.key, required this.visitFee, required this.visitInvalid, required this.addons, required this.onAddons});
  final TextEditingController visitFee;
  final bool visitInvalid;
  final List<ServiceAddon> addons;
  final ValueChanged<List<ServiceAddon>> onAddons;

  @override
  State<ServiceExtrasCard> createState() => _ServiceExtrasCardState();
}

class _ServiceExtrasCardState extends State<ServiceExtrasCard> {
  late bool _visit = (parseVisitFee(widget.visitFee.text) ?? 1) > 0;

  Future<void> _add() async {
    final added = await showDialog<ServiceAddon>(context: context, builder: (_) => const _AddonDialog());
    if (added != null) widget.onAddons([...widget.addons, added]);
  }

  void _setVisit(bool on) => setState(() {
    _visit = on;
    if (!on) widget.visitFee.clear();
  });

  Widget _visitField(Strings s, ZangarColors z) => TextField(
    key: const Key('svc-visit-fee'),
    controller: widget.visitFee,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(
      isDense: true,
      hintText: s['svcVisitFee'],
      prefixText: '+ ',
      suffixText: '₸',
      errorText: widget.visitInvalid ? s['svcVisitInvalid'] : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s['svcExtras'], style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 20)),
        const SizedBox(height: ZSpace.xs),
        Row(
          children: [
            Expanded(
              child: InkWell(
                key: const Key('svc-visit-check'),
                onTap: () => _setVisit(!_visit),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
                  child: Row(
                    children: [
                      Checkbox(value: _visit, onChanged: (v) => _setVisit(v ?? false)),
                      Expanded(child: Text(s['svcVisit'], style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                    ],
                  ),
                ),
              ),
            ),
            if (_visit && !widget.visitInvalid)
              SizedBox(width: 128, child: _visitField(s, z)),
          ],
        ),
        // An invalid sum needs the full width for its message.
        if (_visit && widget.visitInvalid) _visitField(s, z),
        for (var i = 0; i < widget.addons.length; i++) ...[
          const Divider(height: 1),
          Padding(
            key: Key('svc-addon-$i'),
            padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
            child: Row(
              children: [
                Checkbox(value: true, onChanged: (_) => widget.onAddons([...widget.addons]..removeAt(i))),
                Expanded(child: Text(widget.addons[i].title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                DecoratedBox(
                  decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(999)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Text('+${formatPrice(widget.addons[i].price)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                IconButton(
                  key: Key('svc-addon-remove-$i'),
                  tooltip: s['svcAddonRemove'],
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close, color: z.muted),
                  onPressed: () => widget.onAddons([...widget.addons]..removeAt(i)),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: ZSpace.xs),
        OutlinedButton.icon(
          key: const Key('svc-addon-add'),
          onPressed: widget.addons.length >= maxServiceAddons ? null : _add,
          icon: const Icon(Icons.add),
          label: Text(widget.addons.length >= maxServiceAddons ? s['svcAddonMax'] : s['svcAddonAdd']),
        ),
      ],
    );
  }
}

class _AddonDialog extends StatefulWidget {
  const _AddonDialog();
  @override
  State<_AddonDialog> createState() => _AddonDialogState();
}

class _AddonDialogState extends State<_AddonDialog> {
  final _title = TextEditingController();
  final _price = TextEditingController();
  bool _bad = false;

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    super.dispose();
  }

  void _submit() {
    final price = parseVisitFee(_price.text);
    final title = _title.text.trim();
    if (title.isEmpty || title.length > 120 || _price.text.trim().isEmpty || price == null) {
      setState(() => _bad = true);
      return;
    }
    Navigator.pop(context, ServiceAddon(title: title, price: price));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AlertDialog(
      title: Text(s['svcAddonAdd']),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(key: const Key('svc-addon-title'), controller: _title, maxLength: 120, autofocus: true, decoration: InputDecoration(labelText: s['svcAddonTitle'])),
          TextField(
            key: const Key('svc-addon-price'),
            controller: _price,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: s['svcAddonPrice'], suffixText: '₸', errorText: _bad ? s['svcAddonInvalid'] : null),
          ),
        ],
      ),
      actions: [
        TextButton(key: const Key('svc-addon-cancel'), onPressed: () => Navigator.pop(context), child: Text(s['cancel'])),
        FilledButton(key: const Key('svc-addon-confirm'), onPressed: _submit, child: Text(s['svcAddonConfirm'])),
      ],
    );
  }
}
