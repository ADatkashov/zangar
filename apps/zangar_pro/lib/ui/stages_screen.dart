import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'ids.dart';
import 'pro_chrome.dart';
import 'pro_unsaved_guard.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// The server writes the report only while the order is accepted, on the way, on site or in progress.
bool workReportWritable(JobStatus status) => const {
  JobStatus.accepted,
  JobStatus.enRoute,
  JobStatus.arrived,
  JobStatus.inProgress,
}.contains(status);

/// V3.1 «Этапы и комментарий» (127:203280). After the order is closed the same screen only reads.
class StagesScreen extends StatefulWidget {
  const StagesScreen({super.key, required this.api, required this.job});
  final JobStagesApi api;
  final Job job;

  @override
  State<StagesScreen> createState() => _StagesScreenState();
}

class _StagesScreenState extends State<StagesScreen> {
  final _comment = TextEditingController();
  String _saved = '';
  WorkReport? _report;
  bool _loadFailed = false;
  bool _busy = false;
  late bool _editable = workReportWritable(widget.job.status);
  String? _message;

  /// A stage whose request failed keeps its key, so that sending the same name again cannot add it twice.
  (String title, String key)? _unsent;

  bool get _dirty => _editable && _comment.text.trim() != _saved;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final report = await widget.api.workReport(widget.job.id);
      if (!mounted) return;
      setState(() {
        // A comment being typed is not overwritten by what the server still has.
        if (!_dirty) _comment.text = report.comment ?? '';
        _saved = report.comment ?? '';
        _report = report;
        _loadFailed = false;
      });
    } on Object {
      if (mounted) setState(() => _loadFailed = _report == null);
    }
  }

  /// One write at a time; the list is read again after it, whatever the answer was.
  Future<bool> _write(Future<Object?> Function() request) async {
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    var ok = false;
    try {
      await request();
      ok = true;
    } on JobsApiException catch (e) {
      if (e.code == 'stage_limit') {
        _message = s['stageLimit'];
      } else if (e.invalidState || e.notFound) {
        _message = s['stageClosed'];
        if (e.code != 'stage_not_found') _editable = false;
      } else {
        _message = s['stageSaveFailed'];
      }
    } on Object {
      _message = s['stageSaveFailed'];
    }
    await _load();
    if (mounted) setState(() => _busy = false);
    return ok;
  }

  Future<void> _add() async {
    final title = await showDialog<String>(context: context, builder: (_) => _StageNameDialog(initial: _unsent?.$1 ?? ''));
    if (title == null || !mounted) return;
    final key = _unsent?.$1 == title ? _unsent!.$2 : newUuid();
    _unsent = (title, key);
    if (await _write(() => widget.api.addStage(widget.job.id, title, key: key))) _unsent = null;
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final text = _comment.text.trim();
    FocusScope.of(context).unfocus();
    final ok = await _write(() async {
      final stored = await widget.api.saveMasterComment(widget.job.id, text);
      _saved = stored;
      _comment.text = stored;
      return null;
    });
    if (ok) messenger.showSnackBar(SnackBar(content: Text(s['masterCommentSaved'])));
  }

  Widget _stage(Strings s, ZV31 z, WorkStage stage) {
    final next = switch (stage.status) {
      StageStatus.pending => StageStatus.inProgress,
      StageStatus.inProgress => StageStatus.done,
      StageStatus.done => null,
    };
    final (glyph, state, action) = switch (stage.status) {
      StageStatus.pending => (ZV31Glyph.more, 'stagePending', 'stageStart'),
      StageStatus.inProgress => (ZV31Glyph.clock, 'stageInProgress', 'stageMarkDone'),
      StageStatus.done => (ZV31Glyph.checkCircle, 'stageDone', null),
    };
    final can = _editable && next != null;
    return ZV31ListRow(
      key: Key('stage-${stage.id}'),
      icon: glyph,
      title: stage.title,
      subtitle: can ? '${s[state]} · ${s[action!]}' : s[state],
      onTap: can && !_busy ? () => _write(() => widget.api.advanceStage(widget.job.id, stage.id, next)) : null,
    );
  }

  List<Widget> _content(Strings s, ZV31 z, WorkReport report) => [
    if (report.stages.isEmpty)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(s['stagesNone'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
      ),
    for (final stage in report.stages) _stage(s, z, stage),
    if (_editable && report.stages.length < stagesMax) ...[
      const SizedBox(height: 4),
      ZV31Button(
        key: const Key('stage-add'),
        label: s['stageAdd'],
        icon: ZV31Glyph.plus,
        style: ZV31ButtonStyle.tonal,
        medium: true,
        onPressed: _busy ? null : _add,
      ),
    ],
    if (_editable || _saved.isNotEmpty) ...[
      const SizedBox(height: 4),
      ZV31SectionHeader(title: s['masterCommentTitle']),
      const SizedBox(height: 4),
      if (_editable)
        ZV31Input(
          fieldKey: const Key('master-comment'),
          label: s['masterCommentVisible'],
          controller: _comment,
          maxLines: 5,
          maxLength: masterCommentMax,
          onChanged: (_) => setState(() {}),
        )
      else
        Text(_saved, key: const Key('master-comment-text'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
    ],
  ];

  @override
  Widget build(BuildContext context) => ProV31(
    child: Builder(
      builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        final report = _report;
        final text = _comment.text.trim();
        return ProUnsavedGuard(
          listenable: _comment,
          isDirty: () => _dirty,
          onDiscard: () => _comment.text = _saved,
          child: Scaffold(
            appBar: proSubAppBar(context, s['stagesTitle'], centered: true),
            body: report == null
                ? Center(
                    child: _loadFailed
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(s['stagesLoadFailed'], textAlign: TextAlign.center),
                              TextButton(key: const Key('stages-retry'), onPressed: _load, child: Text(s['retry'])),
                            ],
                          )
                        : const CircularProgressIndicator(),
                  )
                : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 20), children: _content(s, z, report)),
            bottomNavigationBar: report == null || (!_editable && _message == null)
                ? null
                : SafeArea(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_message != null)
                            Semantics(
                              liveRegion: true,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  _message!,
                                  key: const Key('stages-message'),
                                  style: ZV31Text.captionStrong.copyWith(color: z.dangerFg),
                                ),
                              ),
                            ),
                          if (_editable)
                            ZV31Button(
                              key: const Key('master-comment-save'),
                              label: s['masterCommentSave'],
                              // The server takes no empty comment.
                              onPressed: _busy || text.isEmpty || !_dirty ? null : _save,
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        );
      },
    ),
  );
}

/// No V3.1 frame exists for naming a new stage: one field and the two buttons of `V3/Dialog`.
class _StageNameDialog extends StatefulWidget {
  const _StageNameDialog({required this.initial});
  final String initial;

  @override
  State<_StageNameDialog> createState() => _StageNameDialogState();
}

class _StageNameDialogState extends State<_StageNameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final title = _name.text.trim();
    return ProV31(
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ZV31Input(
                fieldKey: const Key('stage-name'),
                label: s['stageName'],
                controller: _name,
                maxLength: stageTitleMax,
                onChanged: (_) => setState(() {}),
              ),
              ZV31Button(
                key: const Key('stage-add-confirm'),
                label: s['stageAddConfirm'],
                onPressed: title.isEmpty ? null : () => Navigator.of(context).pop(title),
              ),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close'])),
            ],
          ),
        ),
      ),
    );
  }
}
