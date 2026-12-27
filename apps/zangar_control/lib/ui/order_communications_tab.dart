import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../order_actions/order_actions_api.dart';
import '../order_actions/order_chat_api.dart';
import '../disputes/models.dart';
import '../realtime/live.dart';
import 'order_chat_review_card.dart';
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

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final canRead = AccessScope.can(context, Perm.ordersRead);
    if (!canRead || _forbidden) {
      return ZStateView(
        key: const Key('comm-forbidden'),
        icon: Icons.lock_outline,
        title: s['commTitle'],
        message: s['oaNoPerm'],
      );
    }
    final feed = _feed;
    return ListView(
      key: const Key('order-communications'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Text(
          s['commNoChat'],
          key: const Key('comm-no-chat'),
          style: t.bodySmall?.copyWith(color: z.muted),
        ),
        const SizedBox(height: ZSpace.md),
        if (AccessScope.can(context, Perm.chatReview) &&
            widget.api is OrderChatReviewApi) ...[
          OrderChatReviewCard(
            orderId: widget.orderId,
            api: widget.api as OrderChatReviewApi,
          ),
          const SizedBox(height: ZSpace.md),
        ],
        if (AccessScope.can(context, Perm.disputesResolve)) ...[
          TextField(
            key: const Key('comm-note'),
            controller: _note,
            maxLength: 1000,
            maxLines: 3,
            decoration: InputDecoration(labelText: s['commNoteHint']),
          ),
          if (_noteError != null)
            Text(
              _noteError!,
              key: const Key('comm-note-error'),
              style: TextStyle(color: z.danger),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const Key('comm-note-add'),
              onPressed: _saving ? null : _addNote,
              child: Text(s['commAddNote']),
            ),
          ),
          const SizedBox(height: ZSpace.md),
        ],
        if (_failed)
          ZErrorState(
            key: const Key('comm-error'),
            title: s['commFailed'],
            message: s['loadFailedBody'],
            retryLabel: s['retry'],
            onRetry: _load,
          )
        else if (feed == null)
          const ZSkeleton(height: 96)
        else if (feed.items.isEmpty)
          Text(
            s['commEmpty'],
            key: const Key('comm-empty'),
            style: t.bodyMedium,
          )
        else ...[
          for (final i in feed.items)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_kindLabel(s, i.kind)} · ${formatWhen(s.lang, i.at)}',
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                    if ((i.text ?? '').isNotEmpty)
                      Text(i.text!)
                    else
                      Text(i.action),
                  ],
                ),
              ),
            ),
          if (feed.truncated) Text(s['commTruncated'], style: t.bodySmall),
        ],
      ],
    );
  }
}
