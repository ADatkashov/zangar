import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_strings.dart';

/// The server's lifecycle of a booking, in order. Cancelled, declined and no-show visits have no progress.
const bookingSteps = ['pending', 'confirmed', 'assigned', 'accepted', 'in_progress', 'completed'];

/// Where the visit stands: a check list before it starts, a bar while it runs.
class BookingProgress extends StatelessWidget {
  const BookingProgress(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final current = bookingSteps.indexOf(status);
    if (status == 'in_progress') {
      return MergeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            for (var i = 0; i < bookingSteps.length; i++)
              Expanded(
                child: Container(
                  height: 6,
                  margin: EdgeInsets.only(left: i == 0 ? 0 : 4),
                  decoration: BoxDecoration(
                    color: i <= current ? z.primary : z.divider,
                    borderRadius: BorderRadius.circular(z.radiusFull),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 8),
          Text(s['s_$status'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Semantics(header: true, child: Text(s['progress'], style: ZV31Text.section.copyWith(color: z.ink))),
      ),
      for (final (i, step) in bookingSteps.indexed)
        Semantics(
          label: '${s['s_$step']}, ${s[i == current ? 'stepNow' : (i < current ? 'stepDone' : 'stepWait')]}',
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < current ? z.primary : null,
                  border: Border.all(color: i <= current ? z.primary : z.controlBorder, width: i == current ? 7 : 2),
                ),
                child: i < current ? Text('✓', style: ZV31Text.microStrong.copyWith(color: z.onPrimary)) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(s['s_$step'],
                    style: (i == current ? ZV31Text.bodyStrong : ZV31Text.body)
                        .copyWith(color: i <= current ? z.ink : z.inkMuted)),
              ),
            ]),
          ),
        ),
    ]);
  }
}
