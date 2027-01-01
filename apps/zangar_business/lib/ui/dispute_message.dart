import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'dispute_photos.dart';
import 'strings.dart';

/// One message of the thread: the company's own on the soft primary, everyone else's on the neutral surface.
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
    final z = ZV31.of(context);
    final m = message;
    return Column(
      key: Key('dispute-message-${m.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: m.authorRole == 'business' ? z.primarySoft : z.surfaceAlt,
            borderRadius: BorderRadius.circular(z.radiusControl),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${_actorLabel(s, m.authorRole)} · ${formatDayTime(s, m.createdAt)}', style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
              const SizedBox(height: 4),
              Text(m.body, style: ZV31Text.body.copyWith(color: z.ink)),
            ],
          ),
        ),
        if (m.photos.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final p in m.photos) thumbnail(p, key: Key('dispute-photo-${p.id}'), size: 110)],
          ),
        ],
      ],
    );
  }
}
