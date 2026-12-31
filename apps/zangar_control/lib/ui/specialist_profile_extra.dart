import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../specialists/specialist_profile_api.dart';
import 'admins/admin_parts.dart' show inlineButton;
import 'form_page.dart';
import 'localization/wire_strings.dart';
import 'strings.dart';
import 'wire_errors.dart';

/// Server profile of a specialist (slot 028): counters computed from real orders and reviews, details, documents, edit and
/// (de)activation. Not in the contract and not drawn: photo, e-mail, skills list, "average response time", block-by-reason.
/// Documents are uploaded from the Pro app, so the list is empty until then.
class SpecialistProfileExtra extends StatefulWidget {
  const SpecialistProfileExtra({super.key, required this.api, required this.id});
  final SpecialistProfileApi api;
  final String id;

  @override
  State<SpecialistProfileExtra> createState() => _SpecialistProfileExtraState();
}

class _SpecialistProfileExtraState extends State<SpecialistProfileExtra> {
  late Future<SpecialistProfile> _load = widget.api.profile(widget.id);
  SpecialistProfile? _current;
  bool _busy = false;

  void _reload() => setState(() {
    _current = null;
    _load = widget.api.profile(widget.id);
  });

  Future<void> _edit(SpecialistProfile p) async {
    final saved = await pushFormPage(context, SpecialistEditForm(api: widget.api, profile: p));
    if (saved == true && mounted) _reload();
  }

  Future<void> _toggleActive(SpecialistProfile p) async {
    if (_busy) return;
    final w = WireStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p.active ? w['spfDeactivateTitle'] : w['spfActivateTitle']),
        content: Text(p.name),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(w['cancel'])),
          FilledButton(key: const Key('spf-confirm'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(p.active ? w['spfDeactivate'] : w['spfActivate'])),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final next = await widget.api.setActive(widget.id, active: !p.active);
      if (mounted) setState(() => _current = next);
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _tile(String key, String label, String value) => Container(
    key: Key(key),
    padding: const EdgeInsets.all(ZSpace.sm),
    decoration: BoxDecoration(border: Border.all(color: ZangarColors.of(context).muted.withValues(alpha: 0.25)), borderRadius: BorderRadius.circular(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      ],
    ),
  );

  Widget _body(SpecialistProfile p, WireStrings w) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final specialty = p.specialty(w.lang);
    String line(String k, String? v) => '${w[k]}: ${v == null || v.isEmpty ? '—' : v}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZCard(
          key: const Key('spf-counters'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(w['spfCounters'], style: t.titleMedium)),
                  ZStatusBadge(kind: p.active ? ZStatusKind.success : ZStatusKind.neutral, label: p.active ? w['spfActive'] : w['spfInactive']),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.sm,
                children: [
                  _tile('spf-orders', w['spfOrders'], '${p.orders}'),
                  _tile('spf-completed', w['spfCompleted'], '${p.completed}'),
                  _tile('spf-cancelled', w['spfCancelled'], '${p.cancelled}'),
                  _tile('spf-success', w['spfSuccess'], p.successPercent == null ? '—' : '${p.successPercent}%'),
                  _tile('spf-rating', '${w['spfRating']} (${p.reviews})', p.rating == null ? '—' : p.rating!.toStringAsFixed(1)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        ZCard(
          key: const Key('spf-details'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(w['spfDetails'], style: t.titleMedium),
              const SizedBox(height: ZSpace.xs),
              Text(line('spfSpecialty', specialty)),
              Text(line('spfExperience', p.experienceYears == null ? null : '${p.experienceYears}')),
              Text(line('spfCity', p.city)),
              Text(line('spfLastActivity', p.lastActivityAt == null ? null : wireStamp(p.lastActivityAt!))),
              const SizedBox(height: ZSpace.sm),
              Wrap(
                spacing: ZSpace.xs,
                runSpacing: ZSpace.xs,
                children: [
                  if (AccessScope.can(context, Perm.catalogWrite))
                  OutlinedButton.icon(
                    key: const Key('spf-edit'),
                    style: inlineButton,
                    onPressed: _busy ? null : () => _edit(p),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(w['spfEdit']),
                  ),
                  if (AccessScope.can(context, Perm.catalogWrite))
                  OutlinedButton.icon(
                    key: const Key('spf-active'),
                    style: inlineButton,
                    onPressed: _busy ? null : () => _toggleActive(p),
                    icon: Icon(p.active ? Icons.block : Icons.check_circle_outline),
                    label: Text(p.active ? w['spfDeactivate'] : w['spfActivate']),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        ZCard(
          key: const Key('spf-documents'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(w['spfDocuments'], style: t.titleMedium),
              const SizedBox(height: ZSpace.xs),
              if (p.documents.isEmpty)
                Text(w['spfDocumentsEmpty'], key: const Key('spf-documents-empty'), style: t.bodySmall?.copyWith(color: z.muted))
              else
                for (final d in p.documents)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(w.wire('spfDoc', d.kind))),
                        ZStatusBadge(
                          kind: switch (d.status) {
                            'approved' => ZStatusKind.success,
                            'rejected' => ZStatusKind.declined,
                            _ => ZStatusKind.pending,
                          },
                          label: w.wire('spfDocSt', d.status),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    final cached = _current;
    if (cached != null) return _body(cached, w);
    return FutureBuilder<SpecialistProfile>(
      future: _load,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const ZSkeleton(height: 120);
        if (snap.hasError || !snap.hasData) {
          return Column(
            children: [
              Text(wireErrorText(context, snap.error ?? 'error'), key: const Key('spf-error')),
              TextButton(onPressed: _reload, child: Text(w['retry'])),
            ],
          );
        }
        _current = snap.requireData;
        return _body(snap.requireData, w);
      },
    );
  }
}

/// Edit name, the three specialty labels and the experience; pops `true` once saved (hosted by `pushFormPage`, which adds the
/// unsaved-changes guard and Back).
class SpecialistEditForm extends StatefulWidget {
  const SpecialistEditForm({super.key, required this.api, required this.profile});
  final SpecialistProfileApi api;
  final SpecialistProfile profile;

  @override
  State<SpecialistEditForm> createState() => _SpecialistEditFormState();
}

class _SpecialistEditFormState extends State<SpecialistEditForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.name);
  late final _ru = TextEditingController(text: widget.profile.specialtyRu ?? '');
  late final _kk = TextEditingController(text: widget.profile.specialtyKk ?? '');
  late final _en = TextEditingController(text: widget.profile.specialtyEn ?? '');
  late final _exp = TextEditingController(text: widget.profile.experienceYears?.toString() ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _ru, _kk, _en, _exp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.edit(
        widget.profile.id,
        name: _name.text,
        specialtyRu: _ru.text,
        specialtyKk: _kk.text,
        specialtyEn: _en.text,
        experienceYears: int.tryParse(_exp.text.trim()),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = wireErrorText(context, e);
        });
      }
    }
  }

  Widget _field(TextEditingController c, String label, {Key? key, int max = 80, String? Function(String?)? validator, TextInputType? type}) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.sm),
    child: TextFormField(
      key: key,
      controller: c,
      maxLength: max,
      keyboardType: type,
      validator: validator,
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(w['spfEditTitle'], style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: ZSpace.md),
          _field(_name, w['spfName'], key: const Key('spf-name'), max: 120, validator: (v) => (v ?? '').trim().isEmpty ? w['required'] : null),
          _field(_ru, '${w['spfSpecialty']} (RU)', key: const Key('spf-spec-ru')),
          _field(_kk, '${w['spfSpecialty']} (KK)'),
          _field(_en, '${w['spfSpecialty']} (EN)'),
          _field(
            _exp,
            w['spfExperience'],
            key: const Key('spf-exp'),
            max: 2,
            type: TextInputType.number,
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return null;
              final n = int.tryParse(t);
              return n == null || n < 0 || n > 60 ? w['spfExperienceRange'] : null;
            },
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: Text(_error!, key: const Key('spf-edit-error'))),
          FilledButton(key: const Key('spf-save'), onPressed: _busy ? null : _save, child: Text(w['save'])),
        ],
      ),
    );
  }
}

/// A titled card of the specialist profile.
Widget profileSection(BuildContext context, String title, List<Widget> children, {Key? key}) {
  return ZCard(
    key: key,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(height: ZSpace.sm),
        ...children,
      ],
    ),
  );
}

/// A block that failed to load, with Retry.
Widget profileFailure(BuildContext context, String key, VoidCallback retry) {
  final s = Strings.of(context);
  return Column(
    children: [
      Text(
        s['dirFailed'],
        key: Key(key),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      TextButton(onPressed: retry, child: Text(s['retry'])),
    ],
  );
}
