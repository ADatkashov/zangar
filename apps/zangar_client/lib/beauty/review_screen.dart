import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/route_guard.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';

/// Stars, three yes/no marks and a comment; published after moderation.
class BeautyReviewScreen extends StatefulWidget {
  const BeautyReviewScreen({super.key, required this.store, required this.item});
  final BeautyStore store;
  final ClientAppointment item;

  @override
  State<BeautyReviewScreen> createState() => _BeautyReviewScreenState();
}

class _BeautyReviewScreenState extends State<BeautyReviewScreen> {
  final _comment = TextEditingController();
  int _rating = 0;
  final Set<String> _marks = {};
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    void close() => closeRoute(navigator, route);

    setState(() => _busy = true);
    final comment = _comment.text.trim();
    try {
      await widget.store.api.submitReview(
        widget.item.visit.id,
        rating: _rating,
        punctual: _marks.contains('beReviewPunctual') ? true : null,
        quality: _marks.contains('beReviewQuality') ? true : null,
        tidy: _marks.contains('beReviewTidy') ? true : null,
        comment: comment.isEmpty ? null : comment,
      );
      messenger.showSnackBar(SnackBar(content: Text(s['beReviewModeration'])));
      close();
    } on BeautyException catch (e) {
      if (e.code == 'review_exists') return close();
      messenger.showSnackBar(SnackBar(content: Text(errorText(s, e))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final visit = widget.item.visit;
    return BeautyPage(
      bottom: (context) => BeautyDock(
        child: BeautyButton(key: const Key('review-send'), label: s['beReviewSend'], busy: _busy, onPressed: _rating == 0 ? null : _send),
      ),
      builder: (context) {
        final z = ZV31.of(context);
        final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
        return Column(children: [
          beautyAppBar(context, '${s['beReviewTitle']} №${visit.number}', s['detailsBack']),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              Semantics(header: true, child: Text(s['beReviewHow'], style: ZV31Text.headline.copyWith(color: z.ink))),
              const SizedBox(height: 4),
              Text('${visit.fullTitle} · ${widget.item.partnerName}', style: ZV31Text.body.copyWith(color: z.inkMuted)),
              const SizedBox(height: 12),
              Wrap(children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    key: Key('star-$i'),
                    tooltip: s['beStars'].replaceAll('{n}', '$i'),
                    isSelected: i <= _rating,
                    onPressed: () => setState(() => _rating = i),
                    icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_border_rounded, color: i <= _rating ? z.accent : z.controlBorder, size: 36),
                  ),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final key in const ['beReviewPunctual', 'beReviewQuality', 'beReviewTidy'])
                  BeautyChip(key: Key(key), label: s[key], selected: _marks.contains(key), onTap: () => setState(() => _marks.contains(key) ? _marks.remove(key) : _marks.add(key))),
              ]),
              const SizedBox(height: 16),
              Text(s['beReviewComment'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
              const SizedBox(height: 6),
              TextField(key: const Key('review-comment'), controller: _comment, maxLength: 500, maxLines: 3),
              Text(s['beReviewModeration'], style: muted),
            ]),
          ),
        ]);
      },
    );
  }
}
