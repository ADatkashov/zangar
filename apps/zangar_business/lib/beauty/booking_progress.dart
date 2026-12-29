import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_strings.dart';
import 'beauty_v2.dart';

/// The server's lifecycle of a booking, in order. Cancelled, declined and no-show visits have no progress.
const bookingSteps = ['pending', 'confirmed', 'assigned', 'accepted', 'in_progress', 'completed'];

/// The numbered steps of the detail reference.
class BookingProgress extends StatelessWidget {
  const BookingProgress(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final current = bookingSteps.indexOf(status);
    return BeautyCard(
      child: Column(children: [
        for (final (i, step) in bookingSteps.indexed)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                CircleAvatar(
                  radius: 11,
                  backgroundColor: i <= current ? z.primary : z.primaryContainer,
                  foregroundColor: i <= current ? z.onPrimary : z.muted,
                  child: Text('${i + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s['s_$step'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    Text(s[i == current ? 'stepNow' : (i < current ? 'stepDone' : 'stepWait')],
                        style: t.bodySmall?.copyWith(color: z.muted)),
                  ]),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}
