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
    } on JobsApiException catch (e) {
      if (!mounted) return;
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
