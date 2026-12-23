import 'package:material_ui/material_ui.dart';

/// Previous/next footer of the review queue with the visible range.
class ReviewPager extends StatelessWidget {
  const ReviewPager({super.key, required this.from, required this.to, required this.canPrev, required this.canNext, required this.onPrev, required this.onNext});
  final int from;
  final int to;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(child: Text('$from–$to')),
        IconButton(key: const Key('rv-prev'), tooltip: l.previousPageTooltip, onPressed: canPrev ? onPrev : null, icon: const Icon(Icons.chevron_left)),
        IconButton(key: const Key('rv-next'), tooltip: l.nextPageTooltip, onPressed: canNext ? onNext : null, icon: const Icon(Icons.chevron_right)),
      ],
    );
  }
}
