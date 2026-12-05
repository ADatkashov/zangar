import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import 'async_view.dart';
import 'components.dart';
import 'status_screen.dart';
import 'strings.dart';
import 'strings_booking.dart';
import 'theme.dart';

class RequestsTab extends StatelessWidget {
  const RequestsTab({super.key, required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final scope = BookingScope.of(context);
    // Only load while the tab is visible so a not-connected backend is not hit twice at start-up.
    return ListView(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
      children: [
        Text(s['tabRequests'], style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: ZSpace.sm),
        if (active)
          AsyncList<BookingRequest>(
            key: const Key('requests-list'),
            load: scope.api.mine,
            emptyTitle: s['noRequestsTitle'],
            emptyBody: s['noRequestsBody'],
            builder: (context, list) => Column(children: [
              for (final r in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ZCard(
                    key: Key('request-${r.id}'),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StatusScreen(request: r))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      StatusChip(status: r.status, label: statusLabel(s, r.status)),
                      const SizedBox(height: ZSpace.sm),
                      Text(r.draft.service.title, style: Theme.of(context).textTheme.titleMedium),
                      Text('${formatDay(s.lang, r.draft.slot)}, ${formatTime(r.draft.slot)}'),
                    ]),
                  ),
                ),
            ]),
          ),
      ],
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
