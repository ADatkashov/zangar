import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import '../ui/company_reviews.dart';
import '../ui/price_format.dart';
import '../ui/strings.dart';
import '../ui/v31_company_kit.dart';

/// The hub's «Отзывы» row with «4,8 · 61 отзыв» under it. Read apart from the other figures, as it costs one
/// request per completed order: only on first show, on a new [revision] and on order or review signals.
class HubReviewsRow extends StatefulWidget {
  const HubReviewsRow({super.key, required this.api, required this.revision, required this.onTap});

  /// Null shows the row without figures.
  final OrdersApi? api;
  final int revision;
  final VoidCallback onTap;

  @override
  State<HubReviewsRow> createState() => _HubReviewsRowState();
}

class _HubReviewsRowState extends State<HubReviewsRow> with LiveReload<HubReviewsRow>, AutomaticKeepAliveClientMixin<HubReviewsRow> {
  List<ReviewRow> _rows = const [];
  int _generation = 0;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.review};

  @override
  Future<void> liveReload() => _load();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(HubReviewsRow old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision) _load();
  }

  /// A failed or partial read keeps what is shown: a partial average would pass for the whole one.
  Future<void> _load() async {
    final api = widget.api;
    if (api == null) return;
    final generation = ++_generation;
    try {
      final read = await readCompanyReviews(api);
      if (mounted && generation == _generation && read.unread == 0) setState(() => _rows = read.rows);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = Strings.of(context);
    return ZV31ListRow(
      key: const Key('open-reviews'),
      title: s['hubReviews'],
      subtitle: _rows.isEmpty ? null : '${averageRating(s.lang, _rows)} · ${_rows.length} ${pluralWord(s, 'reviewsCountWord', _rows.length)}',
      leading: const V31Tile(Icons.star_outline),
      onTap: widget.onTap,
    );
  }
}
