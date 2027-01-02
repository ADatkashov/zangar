import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'review_range_button.dart';
import 'review_v31_parts.dart';
import 'strings.dart';

/// Search, period and rating filter of the review queue. With [wide] they are the filter chips of frame 127:246153 on one
/// wrapping row after [leading]: rating, company and period, without a search field.
class ReviewToolbar extends StatelessWidget {
  const ReviewToolbar({
    super.key,
    required this.controller,
    required this.onSearch,
    required this.range,
    required this.onRange,
    required this.rating,
    required this.onRating,
    this.wide = false,
    this.leading = const [],
    this.periodLabel,
    this.companies = const {},
    this.company,
    this.onCompany,
  });
  final TextEditingController controller;
  final VoidCallback onSearch;
  final DateTimeRange? range;
  final ValueChanged<DateTimeRange?> onRange;
  final int? rating;

  /// 0 clears the filter.
  final ValueChanged<int> onRating;
  final bool wide;
  final List<Widget> leading;
  final String? periodLabel;

  /// Company id to name; the filter is drawn only when there is something to choose.
  final Map<String, String> companies;
  final String? company;

  /// '' clears the filter.
  final ValueChanged<String>? onCompany;

  Widget _pill(ZV31 c, {required bool active, required List<Widget> children}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
      decoration: BoxDecoration(
        color: active ? c.primarySoft : c.surface,
        border: Border.all(color: active ? c.primary : c.controlBorder),
        borderRadius: BorderRadius.circular(c.radiusChip),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [...children, Icon(Icons.expand_more, size: 16, color: c.ink)]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = v31Of(context);
    final search = TextField(
      key: const Key('rv-search'),
      controller: controller,
      maxLength: 120,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => onSearch(),
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        hintText: s['rvSearch'],
        suffixIcon: IconButton(onPressed: onSearch, icon: const Icon(Icons.search), tooltip: s['rvSearch']),
      ),
    );
    final ratingMenu = PopupMenuButton<int>(
      key: const Key('rv-rating'),
      tooltip: s['rvRating'],
      onSelected: onRating,
      itemBuilder: (_) => [
        for (var i = 0; i <= 5; i++) PopupMenuItem(value: i, child: Text(i == 0 ? s['reviewsAll'] : '$i ★')),
      ],
      child: _pill(
        c,
        active: rating != null,
        children: [
          Text(
            rating == null ? (wide ? '${s['rvRating']} ' : '${s['reviewsAll']} ') : '$rating ',
            key: const Key('rv-rating-label'),
            style: ZV31Text.label.copyWith(color: c.ink),
          ),
          if (rating != null || !wide) Icon(Icons.star, size: 16, color: c.warningFg),
        ],
      ),
    );
    final companyMenu = PopupMenuButton<String>(
      key: const Key('rv-company'),
      tooltip: s['anaRepCompany'],
      onSelected: onCompany,
      itemBuilder: (_) => [
        PopupMenuItem(value: '', child: Text(s['reviewsAll'])),
        for (final e in companies.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
      ],
      child: _pill(
        c,
        active: company != null,
        children: [Text('${companies[company] ?? s['anaRepCompany']} ', style: ZV31Text.label.copyWith(color: c.ink))],
      ),
    );
    if (wide) {
      return V31ChipRow(
        children: [
          ...leading,
          ratingMenu,
          if (companies.isNotEmpty) companyMenu,
          ReviewRangeButton(range: range, onChanged: onRange, chipLabel: periodLabel),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      child: Row(
        children: [
          Expanded(child: search),
          ReviewRangeButton(range: range, onChanged: onRange),
          ratingMenu,
        ],
      ),
    );
  }
}
