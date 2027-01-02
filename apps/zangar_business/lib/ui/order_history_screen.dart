import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'estimate_detail_screen.dart';
import 'order_history_steps.dart';
import 'order_problem_photos.dart';
import 'order_rows.dart';
import 'order_photos_screen.dart';
import 'order_v31.dart';
import 'price_format.dart' show formatPrice;
import 'order_presentation.dart' show actorLabel, eventActionLabel;
import 'strings.dart';
import 'v31_work_theme.dart';

export 'order_photos_screen.dart';

/// The order chronology (BZ-V3-057): the partner-visible events as steps (titles and actor roles only, subjects and
/// details never reach the partner contract), then the order's materials.
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> with LiveReload<OrderHistoryScreen> {
  List<OrderEvent>? _events;
  List<OrderEstimate> _estimates = const [];
  int? _photoCount;
  bool _failed = false;

  @override
  String get liveBookingId => widget.order.id;

  @override
  Future<void> liveReload() async {
    final events = await widget.api.events(widget.order.id);
    final photos = await widget.api.photos(widget.order.id);
    final estimates = await widget.api.estimates(widget.order.id);
    if (mounted) setState(() { _events = events; _photoCount = photos.length; _estimates = estimates; _failed = false; });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final events = await widget.api.events(widget.order.id);
      if (mounted) setState(() => _events = events);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
    try {
      final photos = await widget.api.photos(widget.order.id);
      if (mounted) setState(() => _photoCount = photos.length);
    } catch (_) {
      // the photos row keeps its label without a count
    }
    try {
      final estimates = await widget.api.estimates(widget.order.id);
      if (mounted) setState(() => _estimates = estimates);
    } catch (_) {
      // no estimate row without data
    }
  }

  OrderEstimate? get _targetEstimate {
    if (_estimates.isEmpty) return null;
    for (final e in _estimates) {
      if (e.status == EstimateStatus.approved) return e;
    }
    return _estimates.last;
  }

  Future<void> _dialog(Key key, String title, String body) => showDialog<void>(
    context: context,
    builder: (_) => V31WorkTheme(
      child: Builder(
        builder: (dialog) => OrderDialog(
          key: key,
          title: title,
          body: body,
          actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: Text(Strings.of(context)['close']))],
        ),
      ),
    ),
  );

  Widget _materials(BuildContext context, Strings s, List<OrderEvent> events) {
    final order = widget.order;
    final changes = [for (final e in events) if (e.action == 'reschedule') e];
    final target = _targetEstimate;
    final note = order.note?.trim() ?? '';
    return Column(children: [
      if (changes.isNotEmpty)
        ZV31ListRow(
          key: const Key('history-changes-row'),
          title: s['historyChanges'],
          subtitle: s['historyReschedules'].replaceAll('{n}', '${changes.length}'),
          leading: const OrderIconTile(Icons.refresh),
          onTap: () => _dialog(
            const Key('history-changes-dialog'),
            s['historyChanges'],
            [for (final e in changes) '${eventActionLabel(s, e.action)} · ${actorLabel(s, e.actorRole)} · ${formatDayTime(s, e.at)}'].join('\n'),
          ),
        ),
      ZV31ListRow(
        key: const Key('history-comments-row'),
        title: s['historyCommentsRow'],
        subtitle: note.isEmpty ? '0' : '1',
        leading: const OrderIconTile(Icons.chat_bubble_outline),
        // The customer's problem photos open with the comment: BZ-V3-035 has no row of its own for them.
        onTap: () => order.problemPhotoCount == 0
            ? _dialog(const Key('history-comments-dialog'), s['historyCommentsRow'], note.isEmpty ? s['historyNoComments'] : note)
            : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _CustomerRequest(widget.api, order))),
      ),
      if (_photoCount != null)
        ZV31ListRow(
          key: const Key('history-photos-row'),
          title: s['historyPhotos'],
          subtitle: '$_photoCount',
          leading: const OrderIconTile(Icons.image_outlined),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderPhotosScreen(api: widget.api, order: order))),
        ),
      if (target != null)
        ZV31ListRow(
          key: const Key('history-estimate-row'),
          title: s['estimatesTitle'],
          subtitle: formatPrice(target.amountTenge),
          leading: const OrderIconTile(Icons.description_outlined),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => EstimateDetailScreen(api: widget.api, order: order, estimate: target)),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => OrderFlowScaffold(body: Builder(builder: _body));

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final events = _events;
    if (_failed && events == null) {
      return BizErrorState(key: const Key('history-screen-error'), title: s['historyFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    return ListView(
      key: const Key('order-history-screen'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        if (events == null)
          const ZSkeleton(key: Key('history-loading'), height: 160)
        else if (events.isEmpty)
          Text(s['historyEmpty'], key: const Key('history-empty'), style: ZV31Text.body.copyWith(color: z.inkMuted))
        else
          OrderHistorySteps(events: events, status: widget.order.status),
        OrderHeading(s['historyMaterials']),
        _materials(context, s, events ?? const []),
      ],
    );
  }
}

class _CustomerRequest extends StatelessWidget {
  const _CustomerRequest(this.api, this.order);
  final OrdersApi api;
  final Order order;

  @override
  Widget build(BuildContext context) => OrderFlowScaffold(
    body: ListView(
      key: const Key('order-customer-request'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [OrderNote(order.note), OrderProblemPhotos(api: api, order: order, plain: true)],
    ),
  );
}
