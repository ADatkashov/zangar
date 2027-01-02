import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_table.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';
import 'beauty_pager.dart';

/// Review publication (`GET /control/reviews`, `PUT .../publication`), V3.1 127:248180. The API has no rejection with a
/// reason; only the action that changes the review's state is offered.
class BeautyReviewsScreen extends StatefulWidget {
  const BeautyReviewsScreen({super.key, required this.api, required this.canPublish});
  final BeautyControlApi api;
  final bool canPublish;

  @override
  State<BeautyReviewsScreen> createState() => _BeautyReviewsScreenState();
}

class _BeautyReviewsScreenState extends State<BeautyReviewsScreen> {
  static const _pageSize = 20;
  bool? _published = false; // the moderation queue first
  int _page = 0;
  int _version = 0;
  String? _selected;

  Future<void> _publish(ControlReview r) async {
    final ok = await runBeauty(context, () => widget.api.setReviewPublished(r.id, !r.review.published));
    if (ok && mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Wrap(
            spacing: 8,
            children: [
              for (final (value, id, label) in const [
                (null, 'all', 'filterAll'),
                (false, 'hidden', 'beautyHidden'),
                (true, 'published', 'beautyPublished'),
              ])
                PChip(
                  key: Key('beauty-reviews-$id'),
                  label: s[label],
                  selected: _published == value,
                  onTap: () => setState(() {
                    _published = value;
                    _page = 0;
                    _selected = null;
                  }),
                ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, bounds) {
              final split = bounds.maxWidth >= sidePanelFrom && MediaQuery.textScalerOf(context).scale(16) <= 20;
              return BeautyLoad<BeautyPageOf<ControlReview>>(
                version: (_published, _page, _version),
                load: () => widget.api.reviews(published: _published, page: _page, size: _pageSize),
                builder: (context, data, _) => _list(context, data, split),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _list(BuildContext context, BeautyPageOf<ControlReview> data, bool split) {
    final s = Strings.of(context);
    if (data.total == 0) {
      return ZStateView(key: const Key('beauty-empty'), icon: Icons.inbox_outlined, title: s['beautyReviewsEmpty']);
    }
    final selected = data.items.where((r) => r.id == _selected).firstOrNull ?? data.items.firstOrNull;
    final list = ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _table(context, data.items, split ? selected?.id : null, split),
        BeautyPager(
          data: data,
          page: _page,
          pageSize: _pageSize,
          onPage: (v) => setState(() {
            _page = v;
            _selected = null;
          }),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: !split || selected == null
          ? list
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: list),
                const SizedBox(width: 16),
                Padding(padding: const EdgeInsets.only(bottom: 24), child: _panel(context, selected)),
              ],
            ),
    );
  }

  PTag _tag(Strings s, ControlReview r) => r.review.published
      ? PTag(tone: PTone.success, label: s['beautyPublished'])
      : PTag(tone: PTone.warning, label: s['beautyHidden']);

  Widget _action(BuildContext context, ControlReview r) {
    final s = Strings.of(context);
    final published = r.review.published;
    final key = Key('beauty-publish-${r.id}');
    const size = WidgetStatePropertyAll(Size(64, 48));
    return published
        ? OutlinedButton(key: key, style: outlineButton(context), onPressed: () => _publish(r), child: Text(s['beautyHide']))
        : FilledButton(
            key: key,
            style: const ButtonStyle(minimumSize: size),
            onPressed: () => _publish(r),
            child: Text(s['beautyPublish']),
          );
  }

  Widget _table(BuildContext context, List<ControlReview> items, String? selectedId, bool split) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PTable(
      minWidth: 640,
      columns: [
        pFlex(s['beautySalonMaster'], 2),
        pFixed(s['beautyColScore'], 90),
        pFlex(s['beautyColComment'], 3),
        pFixed(s['beautyState'], 170),
        if (!split && widget.canPublish) pFixed(s['beautyColAction'], 170),
      ],
      rows: [
        for (final r in items)
          () {
            final who = [?r.review.specialistName, visitTime(r.review.createdAt)].join(' · ');
            final comment = r.review.comment ?? s['beautyNoComment'];
            return (
              key: Key('beauty-review-${r.id}'),
              onTap: split ? () => setState(() => _selected = r.id) : null,
              selected: r.id == selectedId,
              cells: <Widget>[
                PTitleCell(title: Text(r.salonName), caption: who),
                Text('${r.review.rating}'),
                Text(comment, maxLines: 2, overflow: TextOverflow.ellipsis),
                _tag(s, r),
                if (!split && widget.canPublish) _action(context, r),
              ],
              narrow: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${r.salonName} · ${r.review.rating}/5', style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  Text(
                    [who, r.review.serviceTitle, r.appointmentNumber].join(' · '),
                    style: ZV31Text.caption.copyWith(color: z.inkMuted),
                  ),
                  Text(comment),
                  const SizedBox(height: 6),
                  _tag(s, r),
                  // With a side panel the action lives there; without one it belongs to the row.
                  if (!split && widget.canPublish)
                    Padding(padding: const EdgeInsets.only(top: 8), child: _action(context, r)),
                ],
              ),
            );
          }(),
      ],
    );
  }

  Widget _panel(BuildContext context, ControlReview r) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PSidePanel(
      footer: widget.canPublish ? _action(context, r) : null,
      children: [
        Text(r.salonName, style: ZV31Text.subtitle.copyWith(color: z.ink)),
        PLine(s['beautyMaster'], r.review.specialistName ?? '—'),
        PLine(s['beautyColScore'], '${r.review.rating} ${s['beautyOf']} 5'),
        PLine(s['beautyColDate'], visitTime(r.review.createdAt)),
        PLine(s['beautyServices'], r.review.serviceTitle),
        PLine(s['beautyNumber'], r.appointmentNumber),
        Text(r.review.comment ?? s['beautyNoComment'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
      ],
    );
  }
}
