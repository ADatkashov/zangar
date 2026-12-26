import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_chrome.dart';
import 'strings.dart';

import '../jobs/job_filter.dart';
import 'pro_palette.dart';

/// Ref 20: order filters as a full screen (status chips, period chips, sort radios).
/// Service-type checkboxes and sort-by-distance from the mock are absent: the Pro job
/// model carries no service category and no distance, so those sections would be fake.
class JobFilterScreen extends StatefulWidget {
  const JobFilterScreen({super.key, required this.initial});
  final JobFilter initial;

  @override
  State<JobFilterScreen> createState() => _JobFilterScreenState();
}

class _JobFilterScreenState extends State<JobFilterScreen> {
  late final _query = TextEditingController(text: widget.initial.query);
  late String _period = widget.initial.period;
  late String _status = widget.initial.status;
  late String _sort = widget.initial.sort;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, Key key) {
    final z = ZangarColors.of(context);
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: selected ? z.primary : z.skeleton, borderRadius: BorderRadius.circular(12)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[const Icon(Icons.check, color: Colors.white, size: 16), const SizedBox(width: 4)],
            Text(
              label,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: selected ? Colors.white : z.ink),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(BuildContext context, IconData icon, String title, Widget child) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: z.primary, size: 24),
              const SizedBox(width: 10),
              Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          child,
        ],
      ),
    );
  }

  Widget _radioRow(String value, String label, bool selected) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: InkWell(
        key: Key('filter-sort-$value'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _sort = value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? z.primary.withValues(alpha: 0.08) : z.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? z.primary : z.outline.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? z.primary : z.outline, width: 2),
                ),
                child: selected
                    ? Center(
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: Text(s['filterTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['filterSubtitle'], style: t.bodyMedium?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('filter-query'),
            controller: _query,
            decoration: InputDecoration(hintText: s['searchHint'], prefixIcon: const Icon(Icons.search)),
          ),
          const SizedBox(height: ZSpace.md),
          _sectionCard(
            context,
            Icons.layers_outlined,
            s['filterStatus'],
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.sm,
              children: [
                for (final (value, labelKey) in const [
                  ('all', 'filterStatusAll'),
                  ('fresh', 'filterStatusNew'),
                  ('active', 'filterStatusActive'),
                  ('done', 'filterStatusDone'),
                  ('cancelled', 'filterStatusCancelled'),
                ])
                  _chip(s[labelKey], _status == value, () => setState(() => _status = value), Key('filter-status-$value')),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          _sectionCard(
            context,
            Icons.calendar_month_outlined,
            s['filterPeriod'],
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.sm,
              children: [
                for (final (value, labelKey) in const [
                  ('all', 'periodAll'),
                  ('today', 'periodToday'),
                  ('tomorrow', 'periodTomorrow'),
                  ('week', 'periodWeek'),
                ])
                  _chip(s[labelKey], _period == value, () => setState(() => _period = value), Key('period-$value')),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          _sectionCard(
            context,
            Icons.swap_vert,
            s['filterSort'],
            Column(
              children: [
                _radioRow('default', s['sortDefault'], _sort == 'default'),
                _radioRow('time', s['sortTime'], _sort == 'time'),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton(
            key: const Key('filter-apply'),
            onPressed: () => Navigator.pop(context, JobFilter(query: _query.text, period: _period, status: _status, sort: _sort)),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(s['apply']),
          ),
          const SizedBox(height: ZSpace.sm),
          FilledButton(
            key: const Key('filter-reset'),
            onPressed: () => Navigator.pop(context, const JobFilter()),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              backgroundColor: dark ? ProPalette.tileDark : ProPalette.tileSelected,
              foregroundColor: z.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(s['reset']),
          ),
        ],
      ),
    );
  }
}
