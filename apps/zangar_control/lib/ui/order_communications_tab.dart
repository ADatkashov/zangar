import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../order_actions/order_actions_api.dart';
import '../order_actions/order_chat_api.dart';
import '../disputes/models.dart';
import '../realtime/live.dart';
import 'localization/orders_v31_loc.dart';
import 'order_chat_review_card.dart';
import 'order_v31.dart';
import 'strings.dart';

String _kindLabel(Strings s, String kind) {
  if (kind == 'order_event') return s['commKindOrder'];
  if (kind == 'internal_note') return s['commKindNote'];
  if (kind.contains('dispute')) return s['commKindDispute'];
  if (kind.contains('support')) return s['commKindSupport'];
  if (kind.contains('call')) return s['commKindCall'];
  return s['commKindOther'];
}

/// Communications of an order (044): what the server stores (events, dispute/support threads, call requests, operator
/// actions, internal notes), plus the private chat on request (CHAT_REVIEW). Reading needs ORDERS_READ, adding a note
/// DISPUTES_RESOLVE.
class OrderCommunicationsTab extends StatefulWidget {
  const OrderCommunicationsTab({
    super.key,
    required this.orderId,
    required this.api,
  });
  final String orderId;
  final OrderActionsApi api;

  @override
  State<OrderCommunicationsTab> createState() => _OrderCommunicationsTabState();
}

class _OrderCommunicationsTabState extends State<OrderCommunicationsTab> {
  final _note = TextEditingController();
  CommunicationFeed? _feed;
  bool _failed = false;
  bool _forbidden = false;
  bool _saving = false;
  String? _noteError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _forbidden = false;
    });
    try {
      final f = await widget.api.communications(widget.orderId);
      if (mounted) setState(() => _feed = f);
    } on ControlApiException catch (e) {
      if (mounted) {
        setState(() {
          _forbidden = e.forbidden;
          _failed = !e.forbidden;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _refreshLive() => silently(() => widget.api.communications(widget.orderId), (feed) {
    if (!mounted) return;
    setState(() {
      _feed = feed;
      _failed = false;
      _forbidden = false;
    });
  });

  Future<void> _addNote() async {
    final s = Strings.of(context);
    final text = _note.text.trim();
    if (text.isEmpty || text.length > 1000 || _saving) return;
    setState(() {
      _saving = true;
      _noteError = null;
    });
    try {
      await widget.api.addNote(widget.orderId, text);
      _note.clear();
      await _load();
    } on ControlApiException catch (e) {
      if (mounted) _noteError = e.forbidden ? s['oaNoPerm'] : s['oaFailed'];
    } catch (_) {
      if (mounted) _noteError = s['oaFailed'];
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.orderChat,
    bookingId: widget.orderId,
    onRefresh: _refreshLive,
    child: _content(context),
  );

  Widget _content(BuildContext context) => OrderV31Theme(builder: _tab);

  Widget _tab(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final canRead = AccessScope.can(context, Perm.ordersRead);
    if (!canRead || _forbidden) {
      return OrderTabBody31(
        child: ZV31State.noAccess(key: const Key('comm-forbidden'), title: s['commTitle'], body: s['oaNoPerm']),
      );
    }
    final feed = _feed;
    // The private chat opens from a dispute or support row only (frame 127:248646); every read is audited.
    final chat = AccessScope.can(context, Perm.chatReview) && widget.api is OrderChatReviewApi;
    final Widget? note = !AccessScope.can(context, Perm.disputesResolve)
        ? null
        : OrderCard31(
            title: orderV31Text(context, 'noteTitle'),
            children: [
              Text(orderV31Text(context, 'noteLabel'), style: muted),
              const SizedBox(height: 6),
              TextField(
                key: const Key('comm-note'),
                controller: _note,
                maxLength: 1000,
                maxLines: 3,
                decoration: InputDecoration(hintText: orderV31Text(context, 'noteHint'), counterText: ''),
              ),
              if (_noteError != null)
                Text(_noteError!, key: const Key('comm-note-error'), style: ZV31Text.caption.copyWith(color: z.dangerFg)),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('comm-note-add'),
                onPressed: _saving ? null : _addNote,
                icon: const ZV31Icon(ZV31Glyph.plus, size: 20),
                label: Text(s['commAddNote']),
              ),
            ],
          );
    final list = OrderCard31(
      title: s['commTitle'],
      children: [
        if (_failed)
          ZV31State.error(
            key: const Key('comm-error'),
            title: s['commFailed'],
            body: s['loadFailedBody'],
            action: s['retry'],
            onAction: _load,
          )
        else if (feed == null)
          const ZSkeleton(height: 96)
        else if (feed.items.isEmpty)
          Text(s['commEmpty'], key: const Key('comm-empty'), style: ZV31Text.body.copyWith(color: z.ink))
        else ...[
          for (final (n, i) in feed.items.indexed) _row(context, i, n, chat),
          if (feed.truncated) Text(s['commTruncated'], style: muted),
        ],
        const SizedBox(height: 8),
        Text(s['commNoChat'], key: const Key('comm-no-chat'), style: muted),
      ],
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 900;
        // On a narrow screen the note comes before the long list.
        return OrderTabBody31(
          listKey: const Key('order-communications'),
          child: wide
              ? OrderColumns31(endWidth: 340, start: [list], end: [?note])
              : OrderColumns31(start: [?note, list], end: const []),
        );
      },
    );
  }

  Widget _row(BuildContext context, CommunicationItem i, int n, bool chat) {
    final s = Strings.of(context);
    final text = i.text ?? '';
    final note = i.kind == 'internal_note';
    final code = 'act_${i.action}';
    // A code without a translation is not shown to the operator.
    final what = note ? '' : (text.isNotEmpty ? text : (s[code] == code ? '' : s[code]));
    final opens = chat && (i.kind.contains('dispute') || i.kind.contains('support'));
    final row = OrderTileRow31(
      glyph: _glyph(i.kind),
      title: what.isEmpty ? _kindLabel(s, i.kind) : '${_kindLabel(s, i.kind)} · $what',
      subtitle: note && text.isNotEmpty ? '${formatWhen(s.lang, i.at)} — $text' : formatWhen(s.lang, i.at),
    );
    if (!opens) return row;
    return InkWell(
      key: Key('comm-chat-$n'),
      onTap: () => _openChat(context),
      child: Row(children: [Expanded(child: row), const Icon(Icons.chevron_right, size: 20)]),
    );
  }

  Future<void> _openChat(BuildContext context) {
    final s = Strings.of(context);
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(s['chatTitle'])),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [OrderChatReviewCard(orderId: widget.orderId, api: widget.api as OrderChatReviewApi)],
          ),
        ),
      ),
    );
  }

  static ZV31Glyph _glyph(String kind) => switch (kind) {
    'order_event' => ZV31Glyph.clipboard,
    'internal_note' => ZV31Glyph.shield,
    _ when kind.contains('dispute') => ZV31Glyph.alert,
    _ when kind.contains('call') => ZV31Glyph.phone,
    _ => ZV31Glyph.chat,
  };
}
