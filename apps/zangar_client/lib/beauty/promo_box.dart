import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'beauty_text.dart';
import 'beauty_ui.dart';

/// The salon promo code of one visit: type it and apply, or see what it takes off and remove it.
class PromoBox extends StatefulWidget {
  const PromoBox({super.key, required this.code, required this.discount, required this.payable, required this.onApply, required this.onRemove, this.editable = true, this.note});

  /// Null while no code is applied.
  final String? code;
  final int discount;
  final int payable;

  /// Both throw [BeautyException]; the text then appears under the field.
  final Future<void> Function(String code) onApply;
  final Future<void> Function() onRemove;
  final bool editable;

  /// A line under an accepted code, for example why it cannot be applied to this price.
  final String? note;

  @override
  State<PromoBox> createState() => _PromoBoxState();
}

class _PromoBoxState extends State<PromoBox> {
  final _field = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await action();
    } on BeautyException catch (e) {
      error = errorText(s, e);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final code = widget.code;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), 0, u(37), u(18)),
      child: BeautyCard(
        key: const Key('promo-box'),
        child: SizedBox(
          width: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['bePromo'], style: zHomeText(size: u(24), weight: FontWeight.w700, color: c.hint)),
            SizedBox(height: u(8)),
            if (code == null)
              Row(children: [
                Expanded(
                  child: TextField(
                    key: const Key('promo-field'),
                    controller: _field,
                    maxLength: 32,
                    autocorrect: false,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(counterText: ''),
                  ),
                ),
                SizedBox(width: u(16)),
                TextButton(
                  key: const Key('promo-apply'),
                  onPressed: _busy
                      ? null
                      : () {
                          final typed = _field.text.trim();
                          if (typed.isNotEmpty) _run(() => widget.onApply(typed));
                        },
                  child: Text(s['bePromoApply']),
                ),
              ])
            else ...[
              Text(s['bePromoDiscount'].replaceAll('{d}', formatPrice(widget.discount)).replaceAll('{c}', code),
                  key: const Key('promo-applied'), style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.ink)),
              Text(s['bePromoTotal'].replaceAll('{p}', formatPrice(widget.payable)),
                  key: const Key('promo-payable'), style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.price)),
              if (widget.note != null) Text(widget.note!, style: zHomeText(size: u(25), color: c.hint)),
              if (widget.editable)
                TextButton(key: const Key('promo-remove'), onPressed: _busy ? null : () => _run(widget.onRemove), child: Text(s['bePromoRemove'])),
            ],
            if (_error != null) Text(_error!, key: const Key('promo-error'), style: zHomeText(size: u(26), color: c.badge)),
          ]),
        ),
      ),
    );
  }
}
