import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import 'queue_screen.dart' show reasonLabel;
import 'strings.dart';

/// One report and the operator's decision. One tap records one decision (single-flight); the server answers 409 when it was already decided.
class DisputeScreen extends StatefulWidget {
  const DisputeScreen({super.key, required this.dispute, required this.api});
  final Dispute dispute;
  final DisputesApi api;

  @override
  State<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends State<DisputeScreen> {
  DisputeOutcome _outcome = DisputeOutcome.resolved;
  final _resolution = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _resolution.dispose();
    super.dispose();
  }

  Future<void> _decide() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    if (_resolution.text.trim().isEmpty) {
      setState(() => _error = s['resolutionRequired']);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.api.resolve(widget.dispute.id, outcome: _outcome, resolution: _resolution.text);
      if (mounted) nav.pop();
    } on ControlApiException catch (e) {
      if (!mounted) return;
      if (e.alreadyDecided || e.notFound) {
        nav.pop(); // the list reloads from the server and shows the truth
        return;
      }
      setState(() {
        _sending = false;
        _error = s['decideFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['decideFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = widget.dispute;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg), children: [
        Text(reasonLabel(s, d.reason), key: const Key('dispute-reason'), style: t.headlineMedium),
        const SizedBox(height: ZSpace.sm),
        Text('${s['opened']}: ${formatWhen(s.lang, d.createdAt)}', style: t.bodyMedium?.copyWith(color: z.muted)),
        Text('${s['order']}: ${d.bookingId}', style: t.bodyMedium?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.md),
        ZCard(child: Text(d.description, key: const Key('dispute-description'), style: t.bodyLarge)),
        const SizedBox(height: ZSpace.lg),
        Text(s['decisionTitle'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
          ChoiceChip(key: const Key('outcome-resolved'), label: Text(s['outcomeResolved']), selected: _outcome == DisputeOutcome.resolved, onSelected: _sending ? null : (_) => setState(() => _outcome = DisputeOutcome.resolved)),
          ChoiceChip(key: const Key('outcome-rejected'), label: Text(s['outcomeRejected']), selected: _outcome == DisputeOutcome.rejected, onSelected: _sending ? null : (_) => setState(() => _outcome = DisputeOutcome.rejected)),
        ]),
        const SizedBox(height: ZSpace.md),
        TextField(key: const Key('resolution'), controller: _resolution, maxLength: 1000, maxLines: 4, decoration: InputDecoration(labelText: s['resolutionLabel'])),
        if (_error != null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(_error!, key: const Key('decide-error'), style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: FilledButton(key: const Key('decide'), onPressed: _sending ? null : _decide, child: Text(s['confirm']))),
      ),
    );
  }
}
