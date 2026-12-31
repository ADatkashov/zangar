import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/automation_api.dart';
import '../../../marketing/ops/campaigns_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'conditions_editor.dart';
import 'ops_form.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// What an edit starts from: the draft if there is one, else the published definition.
typedef AutomationSource = ({String id, String name, Map<String, dynamic> definition});

/// The marketing audience whose accounts a subject type addresses, or the subject's own rule fields.
String _ruleSubject(String subjectType) => switch (subjectType) {
  'consumer' => 'CLIENT',
  'pro_user' => 'PRO',
  'business_user' => 'BUSINESS',
  _ => subjectType,
};

/// Create a scenario or save a new draft of one. Publishing stays a separate approved step.
class AutomationForm extends StatelessWidget {
  const AutomationForm({super.key, required this.ops, this.source});
  final MarketingOps ops;
  final AutomationSource? source;

  @override
  Widget build(BuildContext context) => OpsLoad<List<Trigger>>(
    prefix: 'auto-triggers',
    load: ops.automations.triggers,
    builder: (context, triggers, _) => _Editor(ops: ops, source: source, triggers: triggers),
  );
}

class _Editor extends StatefulWidget {
  const _Editor({required this.ops, required this.source, required this.triggers});
  final MarketingOps ops;
  final AutomationSource? source;
  final List<Trigger> triggers;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final Map<String, dynamic> _was = widget.source?.definition ?? const {};
  late final _name = TextEditingController(text: widget.source?.name ?? '');
  late final _inactive = TextEditingController(text: '${_was['inactiveDays'] ?? ''}');
  late final _maxAge = TextEditingController(text: '${_was['maxAgeDays'] ?? ''}');
  late final _delay = TextEditingController(text: '${_was['delayMinutes'] ?? 0}');
  late final _task = TextEditingController(text: (_was['action'] as Map<String, dynamic>?)?['taskTitle'] as String? ?? '');
  late final _conditions = ConditionsController(ruleConditions(_was['conditions']));
  late String _trigger = (_was['trigger'] as String?) ?? _available.firstOrNull?.code ?? '';
  late String _campaign = (_was['action'] as Map<String, dynamic>?)?['campaignId'] as String? ?? '';
  String? _preview;

  List<Trigger> get _available => widget.triggers.where((t) => t.available).toList();

  Trigger? get _chosen => _available.where((t) => t.code == _trigger).firstOrNull;

  @override
  void dispose() {
    for (final c in [_name, _inactive, _maxAge, _delay, _task]) {
      c.dispose();
    }
    _conditions.dispose();
    super.dispose();
  }

  AutomationDefinition _definition() {
    final t = _chosen!;
    final push = t.actionType == 'push';
    return (
      trigger: t.code,
      inactiveDays: t.code == 'inactive_customer' ? int.tryParse(_inactive.text.trim()) : null,
      maxAgeDays: int.tryParse(_maxAge.text.trim()),
      conditions: _conditions.value,
      delayMinutes: int.tryParse(_delay.text.trim()) ?? 0,
      actionType: t.actionType,
      campaignId: push ? _campaign : null,
      taskTitle: push ? null : _task.text.trim(),
    );
  }

  Future<void> _save() async {
    final source = widget.source;
    if (source == null) {
      await widget.ops.automations.create(_name.text.trim(), _definition());
    } else {
      await widget.ops.automations.saveDraft(source.id, _definition());
    }
  }

  Future<void> _count() async {
    final l = Loc.of(context);
    String text;
    if (_chosen == null || !_conditions.valid) {
      text = l['mk.fillConditions'];
    } else {
      try {
        final r = await widget.ops.automations.preview(_definition());
        String n(int? v) => v != null ? spaced(v) : (r.belowMinimum ? '< ${r.minimumCohort}' : '—');
        text =
            '${l['mo.auto.matched']}: ${n(r.matched)} · ${l['mo.auto.enrolled']}: ${n(r.alreadyEnrolled)}'
            '${r.actionType == 'push' ? ' · ${l['mo.auto.consented']}: ${n(r.pushConsented)}' : ''}';
      } catch (e) {
        text = opsFailure(l, e);
      }
    }
    if (mounted) setState(() => _preview = text);
  }

  String? Function(String) _range(Loc l, int min, int max) => (v) {
    final n = int.tryParse(v);
    return n == null || n < min || n > max ? l['mk.range'].replaceAll('{a}', '$min').replaceAll('{b}', '$max') : null;
  };

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final t = _chosen;
    final unavailable = widget.triggers.where((x) => !x.available);
    return OpsForm(
      title: l[widget.source == null ? 'mk.auto.create' : 'mk.auto.edit'],
      submitLabel: l['mo.save'],
      submit: _save,
      children: [
        if (widget.source == null)
          opsField(l, 'auto-name', _name, l['mo.name'], required: true, max: 120)
        else
          Text(widget.source!.name, style: Theme.of(context).textTheme.titleMedium),
        opsSelect(
          'auto-trigger',
          l['mo.auto.trigger'],
          t == null ? null : _trigger,
          {for (final x in _available) x.code: codeLabel(l, 'mo.trigger', x.code)},
          (v) => setState(() {
            _trigger = v!;
            _campaign = '';
            _preview = null;
            _conditions.keepOnly(_ruleSubject(_chosen!.subjectType));
          }),
        ),
        if (t != null) OpsNote(t.description),
        for (final x in unavailable) OpsNote('${codeLabel(l, 'mo.trigger', x.code)}: ${x.unavailableReason ?? ''}'),
        if (t != null) ...[
          if (t.code == 'inactive_customer')
            opsField(l, 'auto-inactive', _inactive, l['mo.auto.inactiveDays'], required: true, keyboard: TextInputType.number, check: _range(l, 7, 730)),
          opsField(l, 'auto-delay', _delay, l['mo.auto.delay'], keyboard: TextInputType.number, check: _range(l, 0, 43200)),
          opsField(l, 'auto-max-age', _maxAge, l['mk.auto.maxAge'], keyboard: TextInputType.number, check: _range(l, 1, 365)),
          ConditionsEditor(
            key: ValueKey(_ruleSubject(t.subjectType)),
            controller: _conditions,
            subject: _ruleSubject(t.subjectType),
            options: widget.ops.options,
            onChanged: () => setState(() => _preview = null),
          ),
          if (t.actionType == 'push')
            _campaignPicker(l, _ruleSubject(t.subjectType))
          else
            opsField(l, 'auto-task-title', _task, l['mk.auto.taskTitle'], required: true, max: 160),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const Key('auto-preview'),
              style: inlineButton,
              onPressed: _count,
              icon: const Icon(Icons.visibility_outlined),
              label: Text(l['mk.seg.preview']),
            ),
          ),
          if (_preview != null) Text(_preview!, key: const Key('auto-preview-result')),
          OpsNote(l['mo.auto.dryNote']),
        ],
      ],
    );
  }

  /// Only approved push campaigns marked for automation and addressed to this audience can be sent by a scenario.
  Widget _campaignPicker(Loc l, String audience) => OpsLoad<List<Campaign>>(
    key: ValueKey('auto-campaigns-$audience'),
    prefix: 'auto-campaigns',
    compact: true,
    load: widget.ops.campaigns.list,
    builder: (context, all, _) {
      final names = {
        for (final c in all)
          if (c.channel == 'push' &&
              c.approvalStatus == 'approved' &&
              c.audience['automation'] == true &&
              ((c.audience['recipients'] as String?) ?? 'CLIENT') == audience)
            c.id: c.name,
      };
      if (_campaign.isNotEmpty) names.putIfAbsent(_campaign, () => _campaign);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (names.isEmpty) OpsNote(l['mk.auto.noCampaigns']),
          FormField<String>(
            validator: (_) => _campaign.isEmpty ? l['mo.required'] : null,
            builder: (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                opsSelect('auto-campaign', l['mct.campaign'], _campaign.isEmpty ? null : _campaign, names, (v) => _campaign = v ?? ''),
                if (field.hasError) Text(field.errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
        ],
      );
    },
  );
}
