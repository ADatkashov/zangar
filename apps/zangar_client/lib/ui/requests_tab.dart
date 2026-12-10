import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../shell/shell_header.dart';
import 'async_view.dart';
import 'components.dart';
import 'status_screen.dart';
import 'strings.dart';
import 'strings_booking.dart';
import 'theme.dart';

class RequestsTab extends StatefulWidget {
  const RequestsTab({super.key, required this.active});
  final bool active;

  @override
  State<RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<RequestsTab> {
  bool _history = false;
  int _listRevision = 0;

  Future<void> _openOrder(BookingRequest request) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StatusScreen(request: request)),
    );
    if (mounted && widget.active) setState(() => _listRevision++);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final scope = BookingScope.of(context);
    // Load only while the tab is visible.
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ZSpace.md,
        ZSpace.sm,
        ZSpace.md,
        ZSpace.lg,
      ),
      children: [
        const ShellHeader(),
        const SizedBox(height: ZSpace.md),
        Text(
          s['tabRequests'],
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          spacing: ZSpace.sm,
          runSpacing: ZSpace.xs,
          children: [
            ChoiceChip(
              key: const Key('orders-active'),
              label: Text(s['activeOrders']),
              selected: !_history,
              onSelected: (_) => setState(() => _history = false),
            ),
            ChoiceChip(
              key: const Key('orders-history'),
              label: Text(s['orderHistory']),
              selected: _history,
              onSelected: (_) => setState(() => _history = true),
            ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        if (widget.active)
          AsyncList<BookingRequest>(
            key: ValueKey(_listRevision),
            load: scope.api.mine,
            emptyTitle: s['noRequestsTitle'],
            emptyBody: s['noRequestsBody'],
            builder: (context, list) {
              final orders = list
                  .where((request) => request.status.isActive != _history)
                  .toList();
              if (orders.isEmpty) {
                return StateMessage(
                  key: const Key('orders-filter-empty'),
                  title: s['noOrdersInView'],
                );
              }
              return Column(
                children: [
                  for (final request in orders)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ZSpace.sm),
                      child: _orderCard(context, s, request),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _orderCard(BuildContext context, Strings s, BookingRequest request) {
    final text = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    final draft = request.draft;
    return ZCard(
      key: Key('request-${request.id}'),
      onTap: () => _openOrder(request),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(ZSpace.radius),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ZSpace.sm,
                      vertical: ZSpace.xs,
                    ),
                    child: Text(
                      s['homeServices'],
                      style: text.labelMedium?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: ZSpace.sm),
                Text(draft.service.title, style: text.titleMedium),
                if (request.orderNumber != null)
                  Text(
                    request.orderNumber!,
                    key: Key('order-number-${request.id}'),
                    style: text.bodyMedium?.copyWith(color: colors.muted),
                  ),
                Text(
                  '${formatDay(s.lang, draft.slot)}, ${formatTime(draft.slot)}',
                  style: text.bodyMedium?.copyWith(color: colors.muted),
                ),
                const SizedBox(height: ZSpace.sm),
                StatusChip(
                  status: request.status,
                  label: statusLabel(s, request.status),
                ),
              ],
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Icon(Icons.chevron_right, color: colors.muted),
        ],
      ),
    );
  }
}

String statusLabel(Strings s, BookingStatus st) => switch (st) {
  BookingStatus.pending => s['statusPending'],
  BookingStatus.confirmed => s['statusConfirmed'],
  BookingStatus.declined => s['statusDeclined'],
  BookingStatus.cancelled => s['statusCancelled'],
  BookingStatus.assigned => s['statusAssigned'],
  BookingStatus.accepted => s['statusAccepted'],
  BookingStatus.enRoute => s['statusEnRoute'],
  BookingStatus.arrived => s['statusArrived'],
  BookingStatus.inProgress => s['statusInProgress'],
  BookingStatus.completed => s['statusCompleted'],
};
