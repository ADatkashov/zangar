import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../reviews/reviews_api.dart';
import 'localization/wire_strings.dart';
import 'strings.dart';

/// Wide-screen review table (slot 076/077, ref-090 / ref-120 columns the contract can fill: review text, service and
/// company, order, date, rating, status, row actions). Client name, reason and reject/complaint actions are not in
/// the API and therefore absent.
class ReviewTable extends StatelessWidget {
  const ReviewTable({
    super.key,
    required this.items,
    required this.busy,
    required this.onOpen,
    required this.onToggle,
  });

  final List<ControlReview> items;
  final bool busy;
  final void Function(ControlReview review) onOpen;
  final void Function(ControlReview review, bool published)? onToggle;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget row(ControlReview? r) {
      Widget cell(String text, int flex) => Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: r == null ? Theme.of(context).textTheme.labelLarge : null,
          ),
        ),
      );
      return InkWell(
        key: r == null ? null : Key('review-${r.id}'),
        onTap: r == null || busy ? null : () => onOpen(r),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              cell(r == null ? s['act_review'] : (r.comment ?? '—'), 5),
              cell(
                r == null
                    ? s['ordersThService']
                    : '${r.serviceTitle}\n${r.partnerName}',
                4,
              ),
              cell(r?.orderNumber ?? s['ordersThNumber'], 2),
              cell(r == null ? s['catThCreated'] : wireIsoStamp(r.createdAt), 2),
              cell(r == null ? s['rvRating'] : '${r.rating} ★', 2),
              Expanded(
                flex: 3,
                child: r == null
                    ? Text(s['ordersThStatus'])
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: ZStatusBadge(
                          kind: r.published
                              ? ZStatusKind.success
                              : ZStatusKind.pending,
                          label:
                              s[r.published ? 'rvPublished' : 'reviewsPending'],
                        ),
                      ),
              ),
              SizedBox(
                width: 100,
                child: r == null
                    ? null
                    : Row(
                        children: [
                          IconButton(
                            tooltip: s['rvDetails'],
                            onPressed: busy ? null : () => onOpen(r),
                            icon: const Icon(Icons.visibility_outlined),
                          ),
                          if (onToggle != null)
                          IconButton(
                            key: Key(
                              'review-${r.published ? 'unpublish' : 'publish'}-${r.id}',
                            ),
                            tooltip:
                                s[r.published
                                    ? 'reviewUnpublish'
                                    : 'reviewPublish'],
                            onPressed: busy
                                ? null
                                : () => onToggle!(r, !r.published),
                            icon: Icon(
                              r.published
                                  ? Icons.visibility_off_outlined
                                  : Icons.check_circle_outline,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      key: const Key('reviews-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        ZCard(
          child: Column(
            children: [
              row(null),
              for (final r in items) ...[const Divider(height: 1), row(r)],
            ],
          ),
        ),
      ],
    );
  }
}
