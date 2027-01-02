import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../strings.dart';
import 'soft_look.dart';

/// "Сегодня", "Вчера" or the date, above the first message of a day.
class DaySeparator extends StatelessWidget {
  const DaySeparator({super.key, required this.day, required this.today});

  final DateTime day;
  final DateTime today;

  static String label(ChatStrings s, DateTime day, DateTime today, MaterialLocalizations dates) {
    // Calendar days, not 24-hour spans.
    final diff = DateTime.utc(today.year, today.month, today.day)
        .difference(DateTime.utc(day.year, day.month, day.day))
        .inDays;
    return switch (diff) {
      0 => s['today'],
      1 => s['yesterday'],
      _ => dates.formatMediumDate(day) + (day.year == today.year ? '' : ' ${day.year}'),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (ChatSoftLook.of(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Semantics(
          header: true,
          child: Text(
            label(ChatStrings.of(context), day, today, MaterialLocalizations.of(context)),
            textAlign: TextAlign.center,
            style: ZV31Text.microStrong.copyWith(color: ZV31.of(context).inkMuted),
          ),
        ),
      );
    }
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Semantics(
          header: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(12)),
            child: Text(
              label(ChatStrings.of(context), day, today, MaterialLocalizations.of(context)),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.onPrimaryContainer, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }
}

class OfflineBar extends StatelessWidget {
  const OfflineBar({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('chat-offline'),
        width: double.infinity,
        color: z.pending.bg,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.cloud_off_outlined, size: 18, color: z.pending.fg),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ChatStrings.of(context)['offline'],
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.pending.fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stands where the input was once nothing can be written.
class ClosedFooter extends StatelessWidget {
  const ClosedFooter({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      key: const Key('chat-closed'),
      width: double.infinity,
      decoration: BoxDecoration(color: z.card, border: Border(top: BorderSide(color: z.outline))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.lock_outline, size: 20, color: z.muted),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: z.muted))),
            ],
          ),
        ),
      ),
    );
  }
}
