import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/booking_transport.dart';
import '../home/home_http.dart';
import '../ui/strings.dart';
import '../ui/text_fit.dart';
import 'orders_widgets.dart';

/// One step of the work, as the master or the company named it.
class WorkStage {
  const WorkStage({required this.title, required this.status});
  final String title;

  /// `pending`, `in_progress` or `done`.
  final String status;
}

class WorkReport {
  const WorkReport({this.stages = const [], this.comment});
  final List<WorkStage> stages;
  final String? comment;

  bool get isEmpty => stages.isEmpty && comment == null;
}

/// Home Services `GET /booking-requests/{id}/work-report`.
abstract interface class WorkReportApi {
  Future<WorkReport> workReport(String orderId);
}

/// Null for a backend without it.
WorkReportApi? workReportApi(Object api) => switch (api) {
      WorkReportApi own => own,
      HomeDelegate backend => HttpWorkReport(backend.homeHttp.transport),
      _ => null,
    };

class HttpWorkReport implements WorkReportApi {
  const HttpWorkReport(this.transport);
  final BookingTransport transport;

  @override
  Future<WorkReport> workReport(String orderId) async {
    final j = await transport.json(() => transport.get(transport.uri('/api/v1/booking-requests/$orderId/work-report'))) as Map<String, dynamic>;
    final comment = ((j['masterComment'] as Map<String, dynamic>?)?['comment'] as String?)?.trim();
    return WorkReport(
      stages: [
        for (final s in (j['stages'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>()) WorkStage(title: s['title'] as String, status: s['status'] as String),
      ],
      comment: comment == null || comment.isEmpty ? null : comment,
    );
  }
}

/// The work stages and the master's comment on the order screen. Nothing is drawn while there is neither; a failed
/// re-read keeps what is shown.
class WorkReportSection extends StatefulWidget {
  const WorkReportSection({super.key, required this.orderId, required this.api, required this.revision});
  final String orderId;
  final WorkReportApi api;

  /// Changes whenever the order was read again.
  final Object revision;

  @override
  State<WorkReportSection> createState() => _WorkReportSectionState();
}

class _WorkReportSectionState extends State<WorkReportSection> {
  WorkReport? _report;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(WorkReportSection old) {
    super.didUpdateWidget(old);
    if (old.orderId != widget.orderId || !identical(old.revision, widget.revision)) _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.api.workReport(widget.orderId);
      if (mounted) setState(() => _report = r);
    } on Object {
      // The next read of the order asks again.
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    if (report == null || report.isEmpty) return const SizedBox.shrink();
    final s = Strings.of(context);
    final z = ZV31.of(context);
    Widget card(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Card(child: Padding(padding: const EdgeInsets.all(16), child: child)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (report.stages.isNotEmpty) ...[
        OrderSectionTitle(s['orHStages']),
        card(Column(children: [
          for (final stage in report.stages)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: LayoutBuilder(builder: (context, box) {
                  final state = s['orHStage_${const {'done', 'in_progress'}.contains(stage.status) ? stage.status : 'pending'}'];
                  final stateText = Text(state, style: ZV31Text.caption.copyWith(color: z.inkMuted));
                  // 42: the icon and the two gaps.
                  final beside = wordsFit(context, [stage.title], ZV31Text.bodyStrong, box.maxWidth - 42 - lineWidth(context, state, ZV31Text.caption));
                  return Row(spacing: 10, children: [
                    Icon(
                      switch (stage.status) { 'done' => Icons.check_circle_rounded, 'in_progress' => Icons.timelapse_rounded, _ => Icons.radio_button_unchecked_rounded },
                      size: 22,
                      color: stage.status == 'pending' ? z.inkMuted : z.primary,
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(stage.title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                        if (!beside) stateText,
                      ]),
                    ),
                    if (beside) stateText,
                  ]);
                }),
              ),
            ),
        ])),
      ],
      if (report.comment != null) ...[
        OrderSectionTitle(s['orHMasterComment']),
        card(SizedBox(width: double.infinity, child: Text(report.comment!, key: const Key('history-master-comment'), style: ZV31Text.body.copyWith(color: z.ink)))),
      ],
    ]);
  }
}
