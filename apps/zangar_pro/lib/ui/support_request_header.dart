import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_palette.dart';
import 'strings.dart';

/// Summary card of a ticket (ref 79): icon tile, category, first message and status,
/// then the creation time. No ticket number or assignee: the API has neither.
class SupportRequestHeader extends StatelessWidget {
  const SupportRequestHeader({
    super.key,
    required this.request,
    required this.category,
    required this.message,
  });

  final SupportReq request;
  final String category;
  final String message;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final answered = request.status == 'answered';
    final at = request.createdAt;
    String p(int n) => n.toString().padLeft(2, '0');
    final reply = request.reply?.trim() ?? '';
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ProPalette.tile(dark),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.sms_outlined, color: z.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(category, style: t.titleMedium),
                        ZStatusBadge(
                          kind: answered
                              ? ZStatusKind.success
                              : ZStatusKind.pending,
                          label: answered
                              ? s['statusAnswered']
                              : s['statusOpen'],
                        ),
                      ],
                    ),
                    const SizedBox(height: ZSpace.xs),
                    Text(message, style: t.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: ZSpace.lg),
          Row(
            children: [
              Icon(Icons.calendar_today_outlined, color: z.muted, size: 20),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Text(
                  '${s['ticketCreated']}: ${formatDay(s.lang, at)} ${at.year}, '
                  '${p(at.hour)}:${p(at.minute)}',
                  style: t.bodyMedium?.copyWith(color: z.muted),
                ),
              ),
            ],
          ),
          if (reply.isNotEmpty) ...[
            const Divider(height: ZSpace.lg),
            Text(s['supportReply'], style: t.titleSmall),
            Text(reply, style: t.bodyMedium),
          ],
        ],
      ),
    );
  }
}
