import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'jobs_screen.dart' show kindOf, statusLabel;
import 'strings.dart';

/// One job. Big one-hand buttons for the next step only; every press goes to the server and the screen shows the server's answer.
class JobScreen extends StatefulWidget {
  const JobScreen({super.key, required this.job, required this.api});
  final Job job;
  final JobsApi api;

  @override
  State<JobScreen> createState() => _JobScreenState();
}

class _JobScreenState extends State<JobScreen> {
  late Job _job = widget.job;
  bool _busy = false;
  String? _message;
  List<Estimate> _estimates = const [];

  bool get _priceStage => _job.status == JobStatus.arrived || _job.status == JobStatus.inProgress;
  bool get _hasOpen => _estimates.any((e) => e.status == EstimateStatus.proposed);

  @override
  void initState() {
    super.initState();
    _loadEstimates();
  }

  Future<void> _loadEstimates() async {
    if (_job.status.index < JobStatus.arrived.index) return;
    try {
      final l = await widget.api.estimates(_job.id);
      if (mounted) setState(() => _estimates = l);
    } catch (_) {
      // the list is informational; actions still reach the server and report their own errors
    }
  }

  String _label(Strings s, JobAction a) => s[a.name];

  Future<void> _run(JobAction action) async {
    if (_busy) return; // one request at a time: a double tap must not send the action twice
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await widget.api.act(_job.id, action);
      if (!mounted) return;
      if (result is JobHandedBack) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['handedBack'])));
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _job = result as Job;
        _busy = false;
      });
      _loadEstimates();
    } on JobsApiException catch (e) {
      if (!mounted) return;
      if (e.estimatePending) {
        _loadEstimates();
        setState(() {
          _busy = false;
          _message = s['pricePending'];
        });
        return;
      }
      if (e.invalidState || e.notFound) {
        // someone else changed the job (business reassigned or cancelled it): reload the truth
        try {
          final fresh = (await widget.api.list()).where((j) => j.id == _job.id);
          if (!mounted) return;
          if (fresh.isEmpty) {
            Navigator.of(context).pop();
            return;
          }
          setState(() {
            _job = fresh.first;
            _busy = false;
            _message = s['actionStale'];
          });
          return;
        } catch (_) {
          // fall through to the generic failure
        }
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = s['actionFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = s['actionFailed'];
      });
    }
  }

  Future<void> _confirmDecline() async {
    final s = Strings.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s['declineTitle']),
        content: Text(s['declineBody']),
        actions: [
          TextButton(key: const Key('decline-back'), onPressed: () => Navigator.pop(ctx, false), child: Text(s['cancel'])),
          TextButton(key: const Key('decline-confirm'), onPressed: () => Navigator.pop(ctx, true), child: Text(s['declineConfirm'])),
        ],
      ),
    );
    if (yes == true) await _run(JobAction.decline);
  }

  Future<void> _propose() async {
    final s = Strings.of(context);
    final draft = await showModalBottomSheet<_Draft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ProposeSheet(),
    );
    if (draft == null || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.api.propose(_job.id, kind: draft.kind, title: draft.title, amountTenge: draft.amount, note: draft.note);
      await _loadEstimates();
      if (mounted) setState(() => _busy = false);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      await _loadEstimates();
      setState(() {
        _busy = false;
        _message = e.estimatePending ? s['priceExists'] : s['priceFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = s['priceFailed'];
      });
    }
  }

  Future<void> _withdraw(Estimate e) async {
    final s = Strings.of(context);
    setState(() => _busy = true);
    try {
      await widget.api.withdraw(_job.id, e.id);
    } catch (_) {
      if (mounted) _message = s['priceFailed'];
    }
    await _loadEstimates();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final actions = _job.nextActions;
    final primary = actions.where((a) => a != JobAction.decline).toList();
    final canDecline = actions.contains(JobAction.decline);
    return Scaffold(
      appBar: AppBar(title: Text(_job.serviceTitle)),
      body: ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        Align(alignment: Alignment.centerLeft, child: ZStatusBadge(key: const Key('job-status'), kind: kindOf(_job.status), label: statusLabel(s, _job.status))),
        const SizedBox(height: ZSpace.md),
        ZCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Row(label: s['when'], value: formatWhen(s.lang, _job.slot)),
            const Divider(height: ZSpace.lg),
            _Row(label: s['address'], value: _job.address, valueKey: const Key('job-address')),
            const Divider(height: ZSpace.lg),
            _Row(label: s['note'], value: (_job.note == null || _job.note!.isEmpty) ? s['noNote'] : _job.note!),
          ]),
        ),
        if (_priceStage || _estimates.isNotEmpty) ...[
          const SizedBox(height: ZSpace.md),
          Text(s['priceTitle'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (_estimates.isEmpty) Text(s['noEstimates'], style: t.bodyMedium?.copyWith(color: z.muted)),
          for (final e in _estimates)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('estimate-${e.id}'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${e.kind == EstimateKind.extra ? s['kindExtra'] : s['kindEstimate']}: ${e.title}', style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                  Text('${e.amountTenge} ₸', style: t.titleMedium),
                  if (e.note != null && e.note!.isNotEmpty) Text(e.note!, style: t.bodyMedium?.copyWith(color: z.muted)),
                  const SizedBox(height: ZSpace.sm),
                  ZStatusBadge(
                    kind: switch (e.status) {
                      EstimateStatus.proposed => ZStatusKind.pending,
                      EstimateStatus.approved => ZStatusKind.success,
                      EstimateStatus.rejected => ZStatusKind.declined,
                      EstimateStatus.withdrawn => ZStatusKind.neutral,
                    },
                    label: s['pS${e.status.name}'],
                  ),
                  if (e.status == EstimateStatus.proposed)
                    TextButton(key: Key('withdraw-${e.id}'), onPressed: _busy ? null : () => _withdraw(e), child: Text(s['withdraw'])),
                ]),
              ),
            ),
          if (_priceStage && !_hasOpen)
            OutlinedButton(key: const Key('propose-price'), onPressed: _busy ? null : _propose, child: Text(s['proposePrice'])),
        ],
        if (_message != null) ...[
          const SizedBox(height: ZSpace.md),
          Text(_message!, key: const Key('job-message'), style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
        ],
      ]),
      bottomNavigationBar: actions.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(ZSpace.md),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final a in primary)
                    FilledButton(key: Key('action-${a.name}'), onPressed: _busy ? null : () => _run(a), child: Text(_busy ? '…' : _label(s, a))),
                  if (canDecline) ...[
                    const SizedBox(height: ZSpace.sm),
                    OutlinedButton(key: const Key('action-decline'), onPressed: _busy ? null : _confirmDecline, child: Text(s['decline'])),
                  ],
                ]),
              ),
            ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.valueKey});
  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
      Text(value, key: valueKey, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
    ]);
  }
}


class _Draft {
  const _Draft(this.kind, this.title, this.amount, this.note);
  final EstimateKind kind;
  final String title;
  final int amount;
  final String? note;
}

class _ProposeSheet extends StatefulWidget {
  const _ProposeSheet();

  @override
  State<_ProposeSheet> createState() => _ProposeSheetState();
}

class _ProposeSheetState extends State<_ProposeSheet> {
  EstimateKind _kind = EstimateKind.estimate;
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _titleError, _amountError;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final s = Strings.of(context);
    final title = _title.text.trim();
    final amount = int.tryParse(_amount.text.replaceAll(RegExp(r'\s'), ''));
    setState(() {
      _titleError = title.isEmpty ? s['titleRequired'] : null;
      _amountError = (amount == null || amount < 1 || amount > 10000000) ? s['amountInvalid'] : null;
    });
    if (_titleError != null || _amountError != null) return;
    Navigator.pop(context, _Draft(_kind, title, amount!, _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.md + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SegmentedButton<EstimateKind>(
              segments: [
                ButtonSegment(value: EstimateKind.estimate, label: Text(s['kindEstimate'])),
                ButtonSegment(value: EstimateKind.extra, label: Text(s['kindExtra'])),
              ],
              selected: {_kind},
              onSelectionChanged: (v) => setState(() => _kind = v.first),
            ),
            const SizedBox(height: ZSpace.md),
            TextField(key: const Key('est-title'), controller: _title, decoration: InputDecoration(labelText: s['fieldTitle'], errorText: _titleError)),
            const SizedBox(height: ZSpace.sm),
            TextField(key: const Key('est-amount'), controller: _amount, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s['fieldAmount'], errorText: _amountError)),
            const SizedBox(height: ZSpace.sm),
            TextField(key: const Key('est-note'), controller: _note, decoration: InputDecoration(labelText: s['fieldNote'])),
            const SizedBox(height: ZSpace.md),
            FilledButton(key: const Key('est-send'), onPressed: _submit, child: Text(s['send'])),
          ]),
        ),
      ),
    );
  }
}
