import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/ref_colors.dart';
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
    final c = ZHomeColors.of(context);
    return BeautyPage(
      builder: (context) {
        final u = context.hpx;
        return ListView(children: [
          ZCheckoutHeader(title: s['beReviewTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
          Padding(
            padding: EdgeInsets.all(u(37)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${widget.item.visit.fullTitle} · ${widget.item.partnerName}', style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.ink)),
              SizedBox(height: u(24)),
              Text(s['beReviewRating'], style: zHomeText(size: u(28), color: c.hint)),
              Row(children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    key: Key('star-$i'),
                    tooltip: s['beStars'].replaceAll('{n}', '$i'),
                    onPressed: () => setState(() => _rating = i),
                    icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_border_rounded, color: refStar, size: u(72)),
                  ),
              ]),
              SizedBox(height: u(20)),
              Wrap(spacing: u(14), runSpacing: u(14), children: [
                for (final key in const ['beReviewPunctual', 'beReviewQuality', 'beReviewTidy'])
                  BeautyChip(key: Key(key), label: s[key], selected: _marks.contains(key), onTap: () => setState(() => _marks.contains(key) ? _marks.remove(key) : _marks.add(key))),
              ]),
              SizedBox(height: u(24)),
              TextField(
                key: const Key('review-comment'),
                controller: _comment,
                maxLength: 500,
                maxLines: 4,
                decoration: InputDecoration(labelText: s['beReviewComment'], border: OutlineInputBorder(borderRadius: BorderRadius.circular(u(28)))),
              ),
              Text(s['beReviewModeration'], style: zHomeText(size: u(25), color: c.hint)),
              SizedBox(height: u(24)),
              BeautyButton(key: const Key('review-send'), label: s['beReviewSend'], busy: _busy, onPressed: _rating == 0 ? null : _send),
            ]),
          ),
        ]);
      },
    );
  }
}
