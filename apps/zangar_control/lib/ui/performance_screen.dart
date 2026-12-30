import 'dart:math' as math;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../partners/performance.dart';
import 'access_denied_screen.dart';
import 'strings.dart';
import '../realtime/live.dart';

class PerformanceScreen extends StatefulWidget {
  const PerformanceScreen({
    super.key,
    required this.api,
    required this.id,
    required this.specialist,
    required this.name,
    required this.subtitle,
    required this.onBack,
    required this.onProfile,
  });
  final PerformanceApi api;
  final String id, name, subtitle;
  final bool specialist;
  final VoidCallback onBack, onProfile;
  @override
  State<PerformanceScreen> createState() => _PerformanceScreenState();
}

const _palette = [Color(0xffef505e), Color(0xfff99a30), Color(0xffffc628), Color(0xff9a70ff), Color(0xff7526ef)];

class _PerformanceScreenState extends State<PerformanceScreen> {
  late Future<PerformanceReport> _report = _load();
  Future<PerformanceReport> _load() => widget.api.performance(id: widget.id, specialist: widget.specialist);
  int _metric = 0;

  Future<void> _refreshLive() => silently(_load, (report) {
    if (mounted) setState(() { _report = SynchronousFuture(report); });
  });

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.performance, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) widget.onBack();
      },
      child: Scaffold(
        body: ListView(
          key: const Key('performance-page'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            Row(
              children: [
                BackButton(onPressed: widget.onBack),
                Expanded(
                  child: Text(s['perfTitle'], style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
                IconButton(
                  tooltip: s['refresh'],
                  onPressed: () => setState(() { _report = _load(); }),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ZCard(
              child: Wrap(
                spacing: 16,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: z.primaryContainer,
                        child: Icon(
                          widget.specialist ? Icons.person_outline : Icons.business,
                          color: z.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.name, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                            Text(widget.subtitle, style: t.bodyMedium?.copyWith(color: z.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: OutlinedButton.icon(
                      key: const Key('performance-profile'),
                      onPressed: widget.onProfile,
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: Text(s['perfProfile']),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FutureBuilder<PerformanceReport>(
              future: _report,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 220);
                final error = snapshot.error;
                if (error is ControlApiException && error.forbidden) return AccessDeniedScreen(onHome: widget.onBack);
                final report = snapshot.data;
                if (report == null) {
                  return ZErrorState(
                    title: s['dirFailed'],
                    message: s['perfTitle'],
                    retryLabel: s['retry'],
                    onRetry: () => setState(() { _report = _load(); }),
                  );
                }
                return _content(s, t, z, report);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(Strings s, TextTheme t, ZangarColors z, PerformanceReport r) {
    String number(double? v) => v == null ? '—' : v.toStringAsFixed(2).replaceAll('.', s.lang == 'en' ? '.' : ',');
    final metrics = [
      (s['rvAvg'], number(r.rating), Icons.star_outline, const Color(0xffff9700)),
      (s['perfPublished'], '${r.reviews}', Icons.chat_bubble_outline, z.primary),
      (s['perfCompleted'], '${r.completed}', Icons.work_outline, z.primary),
      (
        s['perfCompletion'],
        r.orders == 0 ? '—' : '${number(100 * r.completed / r.orders)}%',
        Icons.thumb_up_outlined,
        z.primary,
      ),
    ];
    final values = [
      for (final m in r.months)
        switch (_metric) {
          0 => m.rating,
          1 => m.completed.toDouble(),
          _ => m.reviews.toDouble(),
        },
    ];
    final labels = [s['rvRating'], s['tabOrders'], s['tabReviews']];
    return LayoutBuilder(
      builder: (context, box) {
        final scaled = MediaQuery.textScalerOf(context).scale(16) > 20;
        final columns = box.maxWidth >= 920 && !scaled
            ? 4
            : box.maxWidth >= 540 && !scaled
            ? 2
            : 1;
        final half = columns == 4 ? (box.maxWidth - 16) / 2 : box.maxWidth;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final m in metrics)
              SizedBox(
                width: (box.maxWidth - (columns - 1) * 16) / columns,
                child: ZCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: m.$4.withValues(alpha: .1),
                        child: Icon(m.$3, color: m.$4),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.$1, style: t.bodySmall),
                            const SizedBox(height: 6),
                            Text(m.$2, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            SizedBox(
              width: half,
              child: ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['perfChart'], style: t.titleMedium),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (int i = 0; i < 3; i++)
                          ChoiceChip(
                            key: Key('performance-metric-$i'),
                            showCheckmark: false,
                            label: Text(labels[i]),
                            selected: _metric == i,
                            onSelected: (_) => setState(() => _metric = i),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (!scaled && half >= 390) ...[
                      if (values.every((v) => v == null))
                        SizedBox(height: 126, child: Center(child: Text(s['reviewsEmpty'])))
                      else
                        SizedBox(
                          width: double.infinity,
                          height: 126,
                          child: CustomPaint(painter: _Trend(values, z.primary, z.outline, _metric == 0)),
                        ),
                      Row(
                        children: [
                          for (int i = 0; i < r.months.length; i++)
                            Expanded(
                              child: Column(
                                children: [
                                  Text(r.months[i].month.substring(5), style: t.bodySmall),
                                  Text(_metric == 0 ? number(values[i]) : '${values[i]!.toInt()}', style: t.labelSmall),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ] else
                      for (int i = 0; i < r.months.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 16,
                            children: [
                              Text(r.months[i].month),
                              Text(_metric == 0 ? number(values[i]) : '${values[i]!.toInt()}'),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: half,
              child: ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['perfStars'], style: t.titleMedium),
                    const SizedBox(height: 24),
                    Wrap(
                      spacing: 20,
                      runSpacing: 18,
                      alignment: WrapAlignment.spaceEvenly,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox.square(
                          dimension: 156,
                          child: CustomPaint(
                            painter: _Stars(r.stars, z.outline),
                            child: Center(child: Text('${r.reviews}', style: t.titleLarge)),
                          ),
                        ),
                        SizedBox(
                          width: math.max(205, half - 245),
                          child: Column(
                            children: [
                              for (int i = 4; i >= 0; i--)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 7),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.star, size: 16, color: Color(0xffffa300)),
                                      Text(' ${i + 1} '),
                                      if (!scaled)
                                        Expanded(
                                          child: LinearProgressIndicator(
                                            value: r.reviews == 0 ? 0 : r.stars[i] / r.reviews,
                                            color: _palette[i],
                                            backgroundColor: z.outline,
                                            borderRadius: BorderRadius.circular(4),
                                            minHeight: 7,
                                          ),
                                        ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          r.reviews == 0
                                              ? '—'
                                              : '${(r.stars[i] * 100 / r.reviews).round()}% (${r.stars[i]})',
                                          style: t.bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: half,
              child: ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['perfRecent'], style: t.titleMedium),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final entry in [
                          (s['tabOrders'], r.orders30, Icons.receipt_long_outlined),
                          (s['perfCompleted'], r.completed30, Icons.task_alt),
                          (s['st_cancelled'], r.cancelled30, Icons.cancel_outlined),
                        ])
                          SizedBox(
                            width: scaled || half < 400 ? double.infinity : (half - 64) / 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(entry.$3, color: z.primary),
                                const SizedBox(height: 8),
                                Text(entry.$1, style: t.bodySmall),
                                Text('${entry.$2}', style: t.titleLarge),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: half,
              child: ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['perfStrengths'], style: t.titleMedium),
                    const SizedBox(height: 12),
                    if (r.reviews == 0)
                      Text(s['reviewsEmpty'])
                    else
                      for (final entry in [
                        (s['reviewCriteriaPunctual'], r.punctual),
                        (s['reviewCriteriaQuality'], r.quality),
                        (s['reviewCriteriaTidy'], r.tidy),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                color: entry.$2 == 0 ? z.muted : const Color(0xff159264),
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(entry.$1)),
                              Flexible(child: Text('${entry.$2} / ${r.reviews}')),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ),
            Text(s['perfNote'], style: t.bodySmall?.copyWith(color: z.muted)),
          ],
        );
      },
    );
  }
}

class _Stars extends CustomPainter {
  const _Stars(this.stars, this.track);
  final List<int> stars;
  final Color track;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(12);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..color = track;
    canvas.drawOval(rect, pen);
    final total = stars.reduce((a, b) => a + b);
    if (total == 0) return;
    double start = -math.pi / 2;
    for (int i = 4; i >= 0; i--) {
      final sweep = stars[i] * 2 * math.pi / total;
      canvas.drawArc(rect, start, sweep, false, pen..color = _palette[i]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_Stars old) => old.stars != stars || old.track != track;
}

class _Trend extends CustomPainter {
  const _Trend(this.values, this.color, this.grid, this.rating);
  final List<double?> values;
  final Color color, grid;
  final bool rating;
  @override
  void paint(Canvas canvas, Size size) {
    final max = rating ? 5.0 : values.whereType<double>().fold<double>(1, math.max);
    final pen = Paint()..color = grid;
    for (int i = 0; i <= 4; i++) {
      final y = 8 + (size.height - 16) * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), pen);
    }
    Offset? last;
    for (int i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) {
        last = null;
        continue;
      }
      final p = Offset((i + .5) * size.width / values.length, size.height - 8 - (size.height - 16) * v / max);
      if (last != null) {
        canvas.drawLine(
          last,
          p,
          pen
            ..color = color
            ..strokeWidth = 2,
        );
      }
      canvas.drawCircle(p, 4, pen..color = color);
      last = p;
    }
  }

  @override
  bool shouldRepaint(_Trend old) =>
      old.values != values || old.color != color || old.grid != grid || old.rating != rating;
}
