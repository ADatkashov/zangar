import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../net/server_caps.dart';
import '../realtime/live.dart';
import '../reviews/reviews_api.dart';
import '../shell/control_backends.dart';
import 'admins/operator_dialogs.dart' show showReasonDialog;
import 'localization/moderation_v31_loc.dart';
import 'localization/phone_queue_loc.dart';
import 'localization/wire_strings.dart';
import 'moderation_queue_states.dart';
import 'phone_queue.dart';
import 'review_range_button.dart';
import 'review_record.dart';
import 'review_v31_parts.dart';
import 'strings.dart';
import 'wire_errors.dart';

/// Reviews that are not published (frame 127:246153). The filters narrow the loaded queue.
class ReviewModerationView extends StatefulWidget {
  const ReviewModerationView({super.key, required this.api, required this.askReason, required this.tabs});
  final ReviewsApi api;
  final bool askReason;
  final List<Widget> tabs;

  @override
  State<ReviewModerationView> createState() => _ReviewModerationViewState();
}

class _ReviewModerationViewState extends State<ReviewModerationView> {
  List<ControlReview>? _items;
  Object? _error;
  String? _busy, _selected, _company, _rating;
  DateTimeRange? _range;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.api.list(published: false);
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _publish(ControlReview r) async {
    if (_busy != null) return;
    String? reason;
    if (widget.askReason) {
      reason = await showReasonDialog(
        context,
        title: WireStrings.of(context)['rvReasonPublish'],
        body: r.serviceTitle,
        confirm: Strings.of(context)['modPublish'],
        label: WireStrings.of(context)['spqReason'],
        required: false,
      );
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = r.id);
    try {
      await widget.api.setPublished(r.id, true, reason: (reason ?? '').isEmpty ? null : reason);
      await _load();
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  bool _matches(ControlReview r) {
    if (_company != null && r.partnerName != _company) return false;
    if (_rating != null && '${r.rating}' != _rating) return false;
    if (_range == null) return true;
    final at = DateTime.tryParse(r.createdAt)?.toLocal();
    return at != null && !at.isBefore(reviewRangeFrom(_range)!) && at.isBefore(reviewRangeTo(_range)!);
  }

  /// `Не опубликованы · N`; the rating, company and period filters sit in the sheet.
  Widget _phoneChips(BuildContext context, List<ControlReview>? items, bool capped) {
    final l = ModStrings.of(context);
    final count = items == null ? '—' : (capped ? '${ServerCaps.reviews}+' : '${items.length}');
    return QueueChips(
      end: [
        QueueMoreChip(
          active: _rating != null || _company != null || _range != null,
          onTap: () => showQueueSheet(context, (sheet, rebuild) {
            void apply(VoidCallback change) {
              setState(change);
              rebuild();
            }

            return [
              Wrap(
                spacing: 8,
                children: [
                  V31MenuChip(
                    key: const Key('mod-rating'),
                    label: l['rating'],
                    allLabel: l['allRatings'],
                    values: {for (var i = 5; i >= 1; i--) '$i': l.count('ratingOf', i)},
                    value: _rating,
                    onChanged: (v) => apply(() => _rating = v),
                  ),
                  V31MenuChip(
                    key: const Key('mod-company'),
                    label: l['company'],
                    allLabel: l['allCompanies'],
                    values: {for (final r in items ?? const <ControlReview>[]) r.partnerName: r.partnerName},
                    value: _company,
                    onChanged: (v) => apply(() => _company = v),
                  ),
                  ReviewRangeButton(range: _range, chipLabel: l['period'], onChanged: (v) => apply(() => _range = v)),
                ],
              ),
            ];
          }),
        ),
      ],
      children: [
        QueueChip(label: pq(context, 'unpublished').replaceFirst('{n}', count), selected: true, onTap: () {}),
      ],
    );
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.everything, onRefresh: _load, child: _screen(context));

  Widget _screen(BuildContext context) {
    final l = ModStrings.of(context);
    final items = _items;
    final visible = [for (final r in items ?? const <ControlReview>[]) if (_matches(r)) r];
    final insights = ControlBackends.maybeOf(context)?.reviewInsights;
    final capped = (items?.length ?? 0) >= ServerCaps.reviews;
    Widget row(ControlReview r, bool selected, VoidCallback onTap) => ReviewQueueItem(
      key: Key('mod-review-${r.id}'),
      review: r,
      selected: selected,
      onTap: onTap,
    );
    final phone = phoneQueue(context);
    Widget phoneRow(ControlReview r, bool _, VoidCallback onTap) =>
        phoneReviewRow(context, r, key: Key('mod-review-${r.id}'), onTap: onTap);
    ControlReview pick() => visible.firstWhere((r) => r.id == _selected, orElse: () => visible.first);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (phone) ...[
          if (widget.tabs.isNotEmpty) V31ChipRow(children: widget.tabs),
          _phoneChips(context, items, capped),
        ] else
        V31ChipRow(
          children: [
            ...widget.tabs,
            if (items != null)
              V31Pill(label: l.count('unpublished', capped ? '${ServerCaps.reviews}+' : items.length), active: true, trailing: null),
            V31MenuChip(
              key: const Key('mod-rating'),
              label: l['rating'],
              allLabel: l['allRatings'],
              values: {for (var i = 5; i >= 1; i--) '$i': l.count('ratingOf', i)},
              value: _rating,
              onChanged: (v) => setState(() => _rating = v),
            ),
            V31MenuChip(
              key: const Key('mod-company'),
              label: l['company'],
              allLabel: l['allCompanies'],
              values: {for (final r in items ?? const <ControlReview>[]) r.partnerName: r.partnerName},
              value: _company,
              onChanged: (v) => setState(() => _company = v),
            ),
            ReviewRangeButton(range: _range, chipLabel: l['period'], onChanged: (v) => setState(() => _range = v)),
          ],
        ),
        Expanded(
          child: ModerationQueueBody(
            loaded: items != null,
            error: _error,
            empty: visible.isEmpty,
            capped: capped ? ServerCaps.reviews : null,
            onReload: _load,
            wide: (context) {
              final selected = pick();
              final index = visible.indexOf(selected);
              return ReviewWorkspace(
                key: Key('mod-record-${selected.id}'),
                api: widget.api,
                insights: insights,
                review: selected,
                busy: _busy != null,
                publishKey: Key('mod-publish-${selected.id}'),
                onToggle: _publish,
                onNext: index + 1 < visible.length ? () => setState(() => _selected = visible[index + 1].id) : null,
                queue: ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) =>
                      row(visible[i], i == index, () => setState(() => _selected = visible[i].id)),
                ),
              );
            },
            rows: [
              for (final r in visible)
                Builder(
                  builder: (context) => (phone ? phoneRow : row)(r, false, () async {
                    final navigator = Navigator.of(context);
                    await v31OpenRecord(
                      context,
                      r.serviceTitle,
                      ReviewRecord(
                        api: widget.api,
                        insights: insights,
                        review: r,
                        publishKey: Key('mod-publish-${r.id}'),
                        onToggle: (r) async {
                          await _publish(r);
                          if (navigator.canPop()) navigator.pop();
                        },
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
