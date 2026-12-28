import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../order_actions/order_chat_api.dart';
import 'strings.dart';

/// Read-only view of the client–specialist chat. Nothing is fetched until the operator asks, because every read is
/// audited; for the same reason it does not refresh by itself.
class OrderChatReviewCard extends StatefulWidget {
  const OrderChatReviewCard({super.key, required this.orderId, required this.api});

  final String orderId;
  final OrderChatReviewApi api;

  @override
  State<OrderChatReviewCard> createState() => _OrderChatReviewCardState();
}

class _OrderChatReviewCardState extends State<OrderChatReviewCard> {
  List<OrderChatLine>? _lines;
  bool _hasMore = false;
  bool _loading = false;
  String? _errorKey;

  Future<void> _load({int? before}) async {
    setState(() {
      _loading = true;
      _errorKey = null;
    });
    try {
      final page = await widget.api.chat(widget.orderId, before: before);
      if (!mounted) return;
      setState(() {
        _lines = [...page.messages, if (before != null) ...?_lines];
        _hasMore = page.hasMore;
      });
    } on ControlApiException catch (e) {
      if (mounted) {
        setState(() => _errorKey = e.code == 'no_case' ? 'chatNoCase' : (e.forbidden ? 'oaNoPerm' : 'commFailed'));
      }
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'commFailed');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
    final lines = _lines;
    return ZCard(
      key: const Key('order-chat-review'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['chatTitle'], style: t.titleSmall),
          Text(s['chatAudit'], style: muted),
          if (_errorKey != null)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.sm),
              child: Text(s[_errorKey!], key: const Key('chat-review-error')),
            ),
          if (lines != null && lines.isEmpty) Text(s['chatEmpty'], key: const Key('chat-review-empty')),
          if (lines != null && _hasMore)
            TextButton(
              key: const Key('chat-review-earlier'),
              onPressed: _loading ? null : () => _load(before: lines.first.seq),
              child: Text(s['chatEarlier']),
            ),
          for (final line in lines ?? const <OrderChatLine>[])
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${s[line.fromClient ? 'chatFromClient' : 'chatFromPro']} · ${formatWhen(s.lang, line.at)}', style: muted),
                  SelectableText(line.body),
                ],
              ),
            ),
          if (lines == null)
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                key: const Key('chat-review-open'),
                onPressed: _loading ? null : _load,
                child: Text(s['chatOpen']),
              ),
            ),
        ],
      ),
    );
  }
}
