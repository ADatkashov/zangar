import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../shell/scope.dart';
import '../shell/support_center.dart';
import '../ui/strings.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';
import 'order_sheets.dart';

/// Fallback of "Связаться с мастером" when the order chat is not configured: a support request about this order.
Future<bool> showContactSheet(BuildContext context, OrderCardData order) async {
  final sent = await showOrderSheet<bool>(context, (context) => _ContactSheet(order: order));
  return sent ?? false;
}

class _ContactSheet extends StatefulWidget {
  const _ContactSheet({required this.order});
  final OrderCardData order;
  @override
  State<_ContactSheet> createState() => _ContactSheetState();
}

class _ContactSheetState extends State<_ContactSheet> {
  final _text = TextEditingController();
  bool _sending = false;
  String? _error;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final text = _text.text.trim();
    // Checked before sending: with the order number in front, the server would accept an empty message.
    if (text.length < SupportCenter.minLength) {
      setState(() => _error = s['orContactTooShort']);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final body = '${s['orNumber'].replaceAll('{n}', widget.order.orderNumber)}: $text';
    final r = await ShellScope.of(context).support.send(SupportCategory.order, body);
    if (!mounted) return;
    if (r == SupportSend.sent) {
      nav.pop(true);
      return;
    }
    setState(() {
      _sending = false;
      _error = s['orActionFailed'];
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(u(50), 0, u(50), u(30)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['orContactTitle'], style: zHomeText(size: u(42), weight: FontWeight.w800, color: c.ink)),
          SizedBox(height: u(12)),
          Text(s['orContactBody'], key: const Key('contact-body'), style: zHomeText(size: u(30), color: c.hint, height: 1.35)),
          SizedBox(height: u(24)),
          TextField(
            key: const Key('contact-text'),
            controller: _text,
            maxLength: SupportCenter.maxLength - 40,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: zHomeText(size: u(30), color: c.ink),
            decoration: InputDecoration(hintText: s['orContactHint'], hintStyle: zHomeText(size: u(28), color: c.hint), errorText: _error, filled: true, fillColor: c.field, border: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)), borderSide: BorderSide.none)),
          ),
          SizedBox(height: u(20)),
          GradientPill(key: const Key('contact-send'), label: s['orContactSupport'], busy: _sending, onPressed: _send),
        ]),
      ),
    );
  }
}
