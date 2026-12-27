import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_photo_row.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// Ref 33 «Детали заказа»: label and value side by side, stacked when the width or text size demands it.
class JobWorkDetailsCard extends StatelessWidget {
  const JobWorkDetailsCard({super.key, required this.job, required this.estimate, required this.onEstimate});
  final Job job;
  final Estimate? estimate;
  final ValueChanged<Estimate> onEstimate;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final note = job.note?.trim() ?? '';
    final e = estimate;
    final rows = [
      if (note.isNotEmpty) _Line(label: s['workDescription'], value: Text(note)),
      if (job.materialsNeeded) _Line(label: s['materialsShort'], value: Text(s['materialsClarify'])),
      _Line(label: s['timeShort'], value: Text(formatSlotRange(s.lang, job.slot, job.slotEnd))),
      if (e != null)
        InkWell(
          key: const Key('job-estimate-row'),
          onTap: () => onEstimate(e),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: _Line(label: s['estimateTitle'], value: Text('${s['pS${e.status.name}']} · ${ProKit.money(e.amountTenge)}')),
                ),
                Icon(Icons.chevron_right, color: z.muted, size: 22),
              ],
            ),
          ),
        ),
    ];
    return _TitledCard(icon: Icons.assignment_outlined, title: s['jobDetails'], rows: rows);
  }
}

/// Ref 33 «Фото»: one compact line per kind; an empty kind offers to add.
class JobWorkPhotosCard extends StatelessWidget {
  const JobWorkPhotosCard({super.key, required this.photos, required this.onOpen, required this.thumbnail});
  final List<JobPhoto> photos;
  final ValueChanged<PhotoKind> onOpen;
  final Future<String?> Function(String) thumbnail;

  @override
  Widget build(BuildContext context) => _TitledCard(
    key: const Key('job-photos-entry'),
    icon: Icons.image_outlined,
    title: Strings.of(context)['photosListTitle'],
    rows: [
      for (final kind in PhotoKind.values)
        JobPhotoRow(photos: photos, kind: kind, onOpen: onOpen, thumbnail: thumbnail, compact: true),
    ],
  );
}

class _TitledCard extends StatelessWidget {
  const _TitledCard({super.key, required this.icon, required this.title, required this.rows});
  final IconData icon;
  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return ZCard(
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: z.primary, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.ink)),
                ),
              ),
            ],
          ),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 38, color: z.outline.withValues(alpha: 0.55)),
            Padding(padding: const EdgeInsets.only(left: 38), child: rows[i]),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final name = Text(label, style: TextStyle(fontSize: 13, color: z.muted));
    final body = DefaultTextStyle.merge(style: TextStyle(fontSize: 13, color: z.ink, height: 1.35), child: value);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth < 260 * MediaQuery.textScalerOf(context).scale(1)
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, body])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: box.maxWidth * 0.34, child: name),
                  const SizedBox(width: 8),
                  Expanded(child: body),
                ],
              ),
      ),
    );
  }
}
