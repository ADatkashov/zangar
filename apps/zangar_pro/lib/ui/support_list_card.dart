import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

/// One ticket of the support list (ref 78): category and date (with year) on top, the
/// first message line as the title, a preview, the status badge, and a chevron
/// centred vertically at the trailing edge. No ticket number or subject: the API has none.
class SupportListCard extends StatelessWidget {
  const SupportListCard({
    super.key,
    required this.request,
    required this.category,
    required this.title,
    required this.preview,
    required this.onTap,
  });

  final SupportReq request;
  final String category;
  final String title;
  final String preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final r = request;
    final at = r.createdAt;
    String p(int n) => n.toString().padLeft(2, '0');
    final when =
        '${formatDay(s.lang, at)} ${at.year}, ${p(at.hour)}:${p(at.minute)}';
    final answered = r.status == 'answered';
    return ZCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        category,
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          when,
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (preview.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    preview,
                    style: t.bodyMedium?.copyWith(color: z.muted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: ZSpace.sm),
                ZStatusBadge(
                  kind: answered ? ZStatusKind.success : ZStatusKind.pending,
                  label: answered ? s['statusAnswered'] : s['statusOpen'],
                ),
              ],
            ),
          ),
          const SizedBox(width: ZSpace.xs),
          Icon(Icons.chevron_right, color: z.muted, size: 24),
        ],
      ),
    );
  }
}
