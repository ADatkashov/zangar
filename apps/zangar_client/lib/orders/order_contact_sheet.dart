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
    final z = ZV31.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(s['orContactTitle'], style: ZV31Text.title.copyWith(color: z.ink))),
          const SizedBox(height: 8),
          Text(s['orContactBody'], key: const Key('contact-body'), style: ZV31Text.body.copyWith(color: z.inkMuted)),
          const SizedBox(height: 12),
          TextField(
            key: const Key('contact-text'),
            controller: _text,
            maxLength: SupportCenter.maxLength - 40,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: ZV31Text.body.copyWith(color: z.ink),
            decoration: InputDecoration(hintText: s['orContactHint'], hintStyle: ZV31Text.body.copyWith(color: z.inkMuted), errorText: _error),
          ),
          const SizedBox(height: 12),
          GradientPill(key: const Key('contact-send'), label: s['orContactSupport'], busy: _sending, onPressed: _send),
        ]),
      ),
    );
  }
}
