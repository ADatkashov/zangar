import 'package:material_ui/material_ui.dart';

import '../../disputes/dispute_cases_api.dart';
import '../dispute_cards.dart';
import '../dispute_presentation.dart';
import '../dispute_v31.dart';
import '../localization/dispute_v31_loc.dart';
import '../localization/loc.dart';
import '../strings.dart';
import 'dispute_rows.dart';

/// One dispute of the queue (`V3/QueueItem`): order and reason, age or status, service, company and price.
class DisputeQueueRow extends StatelessWidget {
  DisputeQueueRow({required this.row, required this.onTap, this.selected = false})
    : super(key: Key('dispute-${row.id}'));
  final DisputeCaseRow row;
  final VoidCallback onTap;
  final bool selected;

  String _age(BuildContext context) =>
      row.ageHours >= 24 ? '${row.ageHours ~/ 24} ${dv(context, 'day')}' : '${row.ageHours} ${dv(context, 'hour')}';

  @override
  Widget build(BuildContext context) {
    final r = row;
    final s = Strings.of(context);
    final d = disputeFromRow(r);
    final number = r.orderNumber.isEmpty ? '#${r.id.length > 8 ? r.id.substring(0, 8) : r.id}' : '№${r.orderNumber}';
    return V31QueueItem(
      selected: selected,
      onTap: onTap,
      over: '$number · ${reasonLabel(s, r.reason)}',
      title: r.serviceTitle.isEmpty ? r.descriptionPreview : r.serviceTitle,
      under: [
        if (r.partnerName.isNotEmpty) r.partnerName,
        r.photos == 0 ? dv(context, 'noPhotos') : '${dv(context, 'photos')} ${r.photos}',
      ].join(' · '),
      value: r.priceFrom == null ? null : disputePrice(s, d),
      tag: d.isOpen ? V31Tag(label: _age(context), icon: Icons.schedule) : DisputeStatusTag(dispute: d),
    );
  }
}

/// The period filter: a pill opening the date range picker, at most a year.
class DisputePeriodPill extends StatelessWidget {
  const DisputePeriodPill({super.key = const Key('ops-period'), required this.range, required this.onChanged});
  final DateTimeRange? range;
  final ValueChanged<DateTimeRange?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final r = range;
    String day(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    return V31Pill(
      label: r == null ? l['op.period'] : '${day(r.start)} – ${day(r.end)}',
      selected: r != null,
      chevron: true,
      onClear: r == null ? null : () => onChanged(null),
      onTap: () async {
        final now = DateTime.now();
        final messenger = ScaffoldMessenger.of(context);
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(now.year - 3),
          lastDate: DateTime(now.year + 1, 12, 31),
          initialDateRange: r,
        );
        if (picked == null || !context.mounted) return;
        if (picked.duration.inDays > 365) {
          messenger.showSnackBar(SnackBar(content: Text(l['op.periodLimit'])));
          return;
        }
        onChanged(picked);
      },
    );
  }
}
