import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../order_actions/order_actions_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'localization/orders_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'order_stepper.dart';
import 'order_v31.dart';
import 'orders_rows_views.dart';
import 'strings.dart';

/// The problem orders as cards, the left column of Figma 127:246004.
class OrderProblemList extends StatelessWidget {
  const OrderProblemList({super.key, required this.rows, required this.selected, required this.onSelect});

  final List<OrderRowDto> rows;
  final String? selected;
  final void Function(OrderRowDto row) onSelect;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return ListView.separated(
      key: const Key('orders-list'),
      padding: const EdgeInsets.only(bottom: 8),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final o = rows[i];
        final on = o.id == selected;
        final reason = o.problemReason == null ? orderStatusLabel(s, o.status) : w.wire('ordProblemReason', o.problemReason!);
        return Semantics(
          selected: on,
          child: Material(
            color: on ? z.primarySoft : z.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(z.radiusCard),
              side: BorderSide(color: on ? z.primary : z.divider),
            ),
            child: InkWell(
              key: Key('order-${o.id}'),
              borderRadius: BorderRadius.circular(z.radiusCard),
              onTap: () => onSelect(o),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text('${(o.orderNumber ?? '').isEmpty ? '' : '№${o.orderNumber} · '}${o.partnerName}', style: muted),
                    if (o.problem)
                      ZV31StatusTag(
                        orderV31Text(context, 'problem'),
                        key: Key('order-problem-${o.id}'),
                        tone: ZV31Tone.warning,
                      ),
                    Text(reason, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                    Text(
                      '${orderClientLabel(w, o)} · ${orderWhen31(o.slot)}',
                      key: Key('order-client-${o.id}'),
                      style: muted,
                    ),
                    Text(o.priceLabel, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The right column of the problem view: the progress of the selected order and the operators' internal notes.
class OrderProblemAside extends StatefulWidget {
  const OrderProblemAside({super.key, required this.row, required this.api, required this.actions});

  final OrderRowDto row;
  final ControlOrdersApi api;
  final OrderActionsApi? actions;

  @override
  State<OrderProblemAside> createState() => _OrderProblemAsideState();
}

class _OrderProblemAsideState extends State<OrderProblemAside> {
  final _note = TextEditingController();
  List<AuditEvent>? _events;
  CommunicationFeed? _feed;
  bool _eventsFailed = false;
  bool _notesFailed = false;
  bool _saving = false;
  String? _noteError;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    _loadEvents();
    if (AccessScope.can(context, Perm.ordersRead)) _loadNotes();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    try {
      final events = await widget.api.events(widget.row.id);
      if (mounted) setState(() => _events = events);
    } on Object {
      if (mounted) setState(() => _eventsFailed = true);
    }
  }

  Future<void> _loadNotes() async {
    final actions = widget.actions;
    if (actions == null) return;
    try {
      final feed = await actions.communications(widget.row.id);
      if (mounted) {
        setState(() {
          _feed = feed;
          _notesFailed = false;
        });
      }
    } on Object {
      if (mounted) setState(() => _notesFailed = true);
    }
  }

  Future<void> _add() async {
    final s = Strings.of(context);
    final text = _note.text.trim();
    if (text.isEmpty || text.length > 1000 || _saving) return;
    setState(() {
      _saving = true;
      _noteError = null;
    });
    try {
      await widget.actions!.addNote(widget.row.id, text);
      _note.clear();
      await _loadNotes();
    } on Object {
      if (mounted) _noteError = s['oaFailed'];
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final events = _events;
    final o = widget.row;
    final notes = [
      for (final i in _feed?.items ?? const <CommunicationItem>[])
        if (i.kind == 'internal_note') i,
    ];
    final canWrite = widget.actions != null && AccessScope.can(context, Perm.disputesResolve);
    return ListView(
      key: const Key('orders-problem-aside'),
      children: [
        OrderCard31(
          title: s['odProgress'],
          children: [
            if (_eventsFailed)
              Text(s['historyFailed'], style: muted)
            else if (events == null)
              const ZSkeleton(height: 96)
            else
              OrderStepper(order: o.toOrder(), events: events),
          ],
        ),
        if (widget.actions != null) ...[
          const SizedBox(height: 16),
          OrderCard31(
            title: orderV31Text(context, 'notes'),
            children: [
              if (_notesFailed)
                Text(s['commFailed'], style: muted)
              else if (_feed != null && notes.isEmpty)
                Text('—', style: muted),
              for (final n in notes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OrderQuote31(title: orderWhen31(n.at), text: n.text ?? n.action),
                ),
              if (canWrite) ...[
                TextField(
                  key: const Key('aside-note'),
                  controller: _note,
                  maxLength: 1000,
                  maxLines: 2,
                  decoration: InputDecoration(hintText: s['commNoteHint']),
                ),
                if (_noteError != null) Text(_noteError!, style: muted.copyWith(color: z.dangerFg)),
                OutlinedButton(
                  key: const Key('aside-note-add'),
                  onPressed: _saving ? null : _add,
                  child: Text(s['commAddNote']),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
