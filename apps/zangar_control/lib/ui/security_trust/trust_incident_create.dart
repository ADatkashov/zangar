import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_models.dart';
import 'trust_dialog.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

/// New incident. The reason is asked in the confirmation, like for every other change.
class IncidentForm extends StatefulWidget {
  const IncidentForm({super.key, required this.api, required this.onDone});
  final TrustApi api;

  /// Called after every attempt, also when the form was already closed: a request whose answer was lost may still
  /// have created the incident, so the list must be read again.
  final VoidCallback onDone;

  @override
  State<IncidentForm> createState() => _IncidentFormState();
}

class _IncidentFormState extends State<IncidentForm> {
  final _title = TextEditingController();
  String _category = 'ACCESS';
  String _severity = 'P2';
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = TrustStrings.of(context);
    final title = _title.text.trim();
    final reason = await showTrustDialog(
      context,
      title: s['incCreate'],
      body: s.fill('incCreateAsk', {'n': title}),
      confirm: s['incCreate'],
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    var created = false;
    await runTrustChange(context, () async {
      await widget.api.createIncident(title: title, category: _category, severity: _severity, reason: reason);
      created = true;
    });
    widget.onDone();
    if (!mounted) return;
    setState(() => _busy = false);
    if (created) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Text(s['incNew'], style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('incident-title'),
          controller: _title,
          maxLength: 200,
          minLines: 1,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: s['incTitle']),
        ),
        const SizedBox(height: ZSpace.md),
        CodeField(
          key: const Key('incident-category'),
          label: s['category'],
          value: _category,
          labels: s.options(incidentCategories),
          onChanged: (v) => setState(() => _category = v),
        ),
        const SizedBox(height: ZSpace.md),
        CodeField(
          key: const Key('incident-severity'),
          label: s['priority'],
          value: _severity,
          labels: s.options(incidentSeverities),
          onChanged: (v) => setState(() => _severity = v),
        ),
        const SizedBox(height: ZSpace.lg),
        FilledButton(
          key: const Key('incident-create'),
          onPressed: _busy || _title.text.trim().isEmpty ? null : _submit,
          child: Text(s['incCreate']),
        ),
      ],
    );
  }
}
