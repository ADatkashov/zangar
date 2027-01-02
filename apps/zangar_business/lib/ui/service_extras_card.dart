import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'price_format.dart';
import 'service_v31.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

const maxServiceAddons = 10;

/// Parses the visit-fee field: empty is 0; null means invalid.
int? parseVisitFee(String text) {
  final t = text.trim();
  if (t.isEmpty) return 0;
  final v = int.tryParse(t);
  return v == null || v < 0 || v > 100000000 ? null : v;
}

/// The paid add-on options (`addons`, max 10) as the «Дополнения» list of the add and edit frames.
/// They are edited locally and written with `PUT /partner/services/{id}/addons` after the service is saved.
class ServiceAddonsSection extends StatelessWidget {
  const ServiceAddonsSection({super.key, required this.addons, required this.onAddons});
  final List<ServiceAddon> addons;
  final ValueChanged<List<ServiceAddon>> onAddons;

  Future<void> _add(BuildContext context) async {
    final added = await showDialog<ServiceAddon>(context: context, builder: (_) => V31WorkTheme(child: const _AddonDialog()));
    if (added != null) onAddons([...addons, added]);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final full = addons.length >= maxServiceAddons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(s['svcAddonsTitle'], style: ZV31Text.section.copyWith(color: z.ink))),
            TextButton(
              key: const Key('svc-addon-add'),
              onPressed: full ? null : () => _add(context),
              child: Text(full ? s['svcAddonMax'] : s['svcAddonAddShort']),
            ),
          ],
        ),
        for (var i = 0; i < addons.length; i++)
          Row(
            key: Key('svc-addon-$i'),
            children: [
              Expanded(
                child: ZV31ListRow(title: addons[i].title, subtitle: '+${formatPrice(addons[i].price)}', leading: const ServiceTile(Icons.add)),
              ),
              IconButton(
                key: Key('svc-addon-remove-$i'),
                tooltip: s['svcAddonRemove'],
                icon: Icon(Icons.close, color: z.inkMuted),
                onPressed: () => onAddons([...addons]..removeAt(i)),
              ),
            ],
          ),
      ],
    );
  }
}

/// The specialist visit and its fee (`visitFee`).
class ServiceVisitFee extends StatefulWidget {
  const ServiceVisitFee({super.key, required this.visitFee, required this.invalid});
  final TextEditingController visitFee;
  final bool invalid;

  @override
  State<ServiceVisitFee> createState() => _ServiceVisitFeeState();
}

class _ServiceVisitFeeState extends State<ServiceVisitFee> {
  late bool _visit = (parseVisitFee(widget.visitFee.text) ?? 1) > 0;

  void _setVisit(bool on) => setState(() {
    _visit = on;
    if (!on) widget.visitFee.clear();
  });

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const Key('svc-visit-check'),
          onTap: () => _setVisit(!_visit),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              children: [
                Expanded(child: Text(s['svcVisit'], style: ZV31Text.subtitle.copyWith(color: z.ink))),
                Checkbox(value: _visit, onChanged: (v) => _setVisit(v ?? false)),
              ],
            ),
          ),
        ),
        if (_visit)
          TextField(
            key: const Key('svc-visit-fee'),
            controller: widget.visitFee,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              hintText: s['svcVisitFee'],
              prefixText: '+ ',
              suffixText: '₸',
              errorText: widget.invalid ? s['svcVisitInvalid'] : null,
              errorMaxLines: 2,
            ),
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
