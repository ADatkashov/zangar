import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'dispute_photos.dart';
import 'strings.dart';

class DisputeMessage extends StatelessWidget {
  const DisputeMessage({super.key, required this.message, required this.thumbnail});

  final ThreadMessage message;
  final DisputeThumbnailBuilder thumbnail;

  String _actorLabel(Strings s, String role) => switch (role) {
    'consumer' => s['disputeClientActor'],
    'business' => s['disputeCompanyActor'],
    'pro' => s['disputeProActor'],
    'control' => s['disputeControlActor'],
    _ => role,
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final m = message;
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return ZCard(
      key: Key('dispute-message-${m.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_actorLabel(s, m.authorRole), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              Text(formatDayTime(s, m.createdAt), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          Text(m.body),
          if (m.photos.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.sm,
              children: [for (final p in m.photos) thumbnail(p, key: Key('dispute-photo-${p.id}'))],
            ),
          ],
        ],
      ),
    );
  }
}
