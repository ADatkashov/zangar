import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'beauty_text.dart';
import 'beauty_ui.dart';

/// The salon promo code of one visit: type it and apply, or see what it takes off and remove it.
class PromoBox extends StatefulWidget {
  const PromoBox({super.key, required this.code, required this.discount, required this.payable, required this.onApply, required this.onRemove, this.editable = true, this.note, this.margin});

  /// Null while no code is applied.
  final String? code;
  final int discount;
  final int payable;

  /// Both throw [BeautyException]; the text then appears under the field.
  final Future<void> Function(String code) onApply;
  final Future<void> Function() onRemove;
  final bool editable;

  /// Outer space; null keeps the side margins of the older blocks.
  final EdgeInsetsGeometry? margin;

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
    final z = ZV31.of(context);
    final code = widget.code;
    return Padding(
      padding: widget.margin ?? EdgeInsets.fromLTRB(context.hpx(37), 0, context.hpx(37), context.hpx(18)),
      child: BeautyCard(
        key: const Key('promo-box'),
        child: SizedBox(
          width: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['bePromo'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
            const SizedBox(height: 8),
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
                const SizedBox(width: 12),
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
                  key: const Key('promo-applied'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
              Text(s['bePromoTotal'].replaceAll('{p}', formatPrice(widget.payable)),
                  key: const Key('promo-payable'), style: ZV31Text.section.copyWith(color: z.primary)),
              if (widget.note != null) Text(widget.note!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              if (widget.editable)
                TextButton(key: const Key('promo-remove'), onPressed: _busy ? null : () => _run(widget.onRemove), child: Text(s['bePromoRemove'])),
            ],
            if (_error != null) Text(_error!, key: const Key('promo-error'), style: ZV31Text.caption.copyWith(color: z.dangerFg)),
          ]),
        ),
      ),
    );
  }
}
