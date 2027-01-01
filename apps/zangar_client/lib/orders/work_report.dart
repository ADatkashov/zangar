import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/booking_transport.dart';
import '../home/home_http.dart';
import '../ui/strings.dart';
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
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    Widget card(Widget child) => Padding(
          padding: EdgeInsets.fromLTRB(u(40), u(10), u(40), 0),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(u(28)),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
            child: child,
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (report.stages.isNotEmpty) ...[
        OrderSectionTitle(s['orHStages']),
        card(Column(children: [
          for (final stage in report.stages)
            MergeSemantics(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: u(10)),
                child: Row(children: [
                  Icon(
                    switch (stage.status) { 'done' => Icons.check_circle_rounded, 'in_progress' => Icons.timelapse_rounded, _ => Icons.radio_button_unchecked_rounded },
                    size: u(44),
                    color: stage.status == 'pending' ? c.hint : c.accent,
                  ),
                  SizedBox(width: u(20)),
                  Expanded(child: Text(stage.title, style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.ink))),
                  SizedBox(width: u(14)),
                  Text(s['orHStage_${const {'done', 'in_progress'}.contains(stage.status) ? stage.status : 'pending'}'], style: zHomeText(size: u(24), color: c.hint)),
                ]),
              ),
            ),
        ])),
      ],
      if (report.comment != null) ...[
        OrderSectionTitle(s['orHMasterComment']),
        card(Text(report.comment!, key: const Key('history-master-comment'), style: zHomeText(size: u(28), color: c.ink, height: 1.35))),
      ],
    ]);
  }
}
