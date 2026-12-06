import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'strings.dart';

String formatPrice(int v) {
  final digits = v.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(' ');
    out.write(digits[i]);
  }
  return '$out ₸';
}

/// The company's offers: create, edit price/texts/hours, remove from or return to the catalog. Everything is read from and written to the server.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key, required this.api});
  final ServicesApi api;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  List<OfferService>? _list;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final l = await widget.api.list();
      if (!mounted) return;
      setState(() => _list = l);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _edit([OfferService? s]) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ServiceFormScreen(api: widget.api, existing: s)));
    if (mounted) _load(); // always show what the server holds
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['svcTitle']), actions: [
        IconButton(key: const Key('refresh-services'), tooltip: s['refresh'], onPressed: _load, icon: const Icon(Icons.refresh)),
      ]),
      body: _body(s),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: FilledButton.icon(key: const Key('add-service'), onPressed: () => _edit(), icon: const Icon(Icons.add), label: Text(s['svcAdd'])),
        ),
      ),
    );
  }

  Widget _body(Strings s) {
    if (_failed && _list == null) {
      return ZErrorState(key: const Key('services-error'), title: s['svcLoadFailed'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final l = _list;
    if (l == null) return const Center(child: CircularProgressIndicator());
    if (l.isEmpty) return ZEmptyState(key: const Key('services-empty'), title: s['svcEmptyTitle'], message: s['svcEmptyBody'], actionLabel: s['refresh'], onAction: _load);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: l.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
        itemBuilder: (context, i) {
          final o = l[i];
          return ZCard(
            key: Key('service-${o.id}'),
            onTap: () => _edit(o),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: ZSpace.xs),
              ZStatusBadge(kind: o.active ? ZStatusKind.success : ZStatusKind.neutral, label: o.active ? s['svcActive'] : s['svcInactive']),
              const SizedBox(height: ZSpace.xs),
              Text('${s['svcFrom']} ${formatPrice(o.priceFrom)}', style: Theme.of(context).textTheme.bodyLarge),
              Text('${o.masterName} · ${o.workStart}–${o.workEnd}', style: TextStyle(color: ZangarColors.of(context).muted)),
            ]),
          );
        },
      ),
    );
  }
}

final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

class ServiceFormScreen extends StatefulWidget {
  const ServiceFormScreen({super.key, required this.api, this.existing});
  final ServicesApi api;
  final OfferService? existing;

  @override
  State<ServiceFormScreen> createState() => _ServiceFormScreenState();
}

class _ServiceFormScreenState extends State<ServiceFormScreen> {
  static const slotChoices = [15, 30, 45, 60, 90, 120, 180];
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _summary = TextEditingController(text: widget.existing?.summary);
  late final _price = TextEditingController(text: widget.existing?.priceFrom.toString());
  late final _master = TextEditingController(text: widget.existing?.masterName);
  late final _included = TextEditingController(text: widget.existing?.included.join('\n'));
  late final _start = TextEditingController(text: widget.existing?.workStart ?? '09:00');
  late final _end = TextEditingController(text: widget.existing?.workEnd ?? '20:00');
  late int _slot = widget.existing?.slotMinutes ?? 60;
  late bool _active = widget.existing?.active ?? true;
  bool _sending = false;
  String? _error;
  Set<String> _invalid = {};

  @override
  void dispose() {
    for (final c in [_title, _summary, _price, _master, _included, _start, _end]) {
      c.dispose();
    }
    super.dispose();
  }

  OfferInput? _validated() {
    final bad = <String>{};
    final price = int.tryParse(_price.text.trim());
    if (_title.text.trim().isEmpty) bad.add('title');
    if (_summary.text.trim().isEmpty) bad.add('summary');
    if (_master.text.trim().isEmpty) bad.add('master');
    if (price == null || price < 0 || price > 100000000) bad.add('price');
    if (!_hhmm.hasMatch(_start.text.trim())) bad.add('start');
    if (!_hhmm.hasMatch(_end.text.trim())) bad.add('end');
    final lines = [for (final l in _included.text.split('\n')) if (l.trim().isNotEmpty) l.trim()];
    if (lines.length > 12 || lines.any((l) => l.length > 120)) bad.add('included');
    setState(() => _invalid = bad);
    if (bad.isNotEmpty) return null;
    return OfferInput(title: _title.text, summary: _summary.text, priceFrom: price!, masterName: _master.text, included: lines, workStart: _start.text.trim(), workEnd: _end.text.trim(), slotMinutes: _slot);
  }

  Future<void> _save() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final input = _validated();
    if (input == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final e = widget.existing;
      if (e == null) {
        await widget.api.create(input);
      } else {
        await widget.api.update(e.id, input);
      }
      if (mounted) nav.pop();
    } on ServicesApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.scheduleLocked
            ? s['svcScheduleLocked']
            : e.invalidHours
                ? s['svcInvalidHours']
                : e.notFound
                    ? s['svcGone']
                    : s['svcSaveFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['svcSaveFailed'];
      });
    }
  }

  Future<void> _toggle() async {
    final e = widget.existing;
    if (e == null || _sending) return;
    final s = Strings.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final updated = await widget.api.setActive(e.id, active: !_active);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _active = updated.active;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['svcSaveFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    String? err(String k, String key) => _invalid.contains(k) ? s[key] : null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? s['svcAdd'] : s['svcEdit'])),
      body: ListView(padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.lg), children: [
        TextField(key: const Key('svc-title'), controller: _title, maxLength: 120, decoration: InputDecoration(labelText: s['svcName'], errorText: err('title', 'svcRequired'))),
        const SizedBox(height: ZSpace.sm),
        TextField(key: const Key('svc-summary'), controller: _summary, maxLength: 500, maxLines: 3, decoration: InputDecoration(labelText: s['svcSummary'], errorText: err('summary', 'svcRequired'))),
        const SizedBox(height: ZSpace.sm),
        TextField(
          key: const Key('svc-price'),
          controller: _price,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: s['svcPrice'], suffixText: '₸', errorText: err('price', 'svcPriceInvalid')),
        ),
        const SizedBox(height: ZSpace.md),
        TextField(key: const Key('svc-master'), controller: _master, maxLength: 120, decoration: InputDecoration(labelText: s['svcMaster'], errorText: err('master', 'svcRequired'))),
        const SizedBox(height: ZSpace.sm),
        TextField(key: const Key('svc-included'), controller: _included, minLines: 2, maxLines: 6, decoration: InputDecoration(labelText: s['svcIncluded'], helperText: s['svcIncludedHelp'], errorText: err('included', 'svcIncludedInvalid'))),
        const SizedBox(height: ZSpace.md),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: TextField(key: const Key('svc-start'), controller: _start, keyboardType: TextInputType.datetime, decoration: InputDecoration(labelText: s['svcFromTime'], errorText: err('start', 'svcTimeInvalid')))),
          const SizedBox(width: ZSpace.md),
          Expanded(child: TextField(key: const Key('svc-end'), controller: _end, keyboardType: TextInputType.datetime, decoration: InputDecoration(labelText: s['svcToTime'], errorText: err('end', 'svcTimeInvalid')))),
        ]),
        const SizedBox(height: ZSpace.md),
        DropdownButtonFormField<int>(
          key: const Key('svc-slot'),
          initialValue: _slot,
          isExpanded: true,
          decoration: InputDecoration(labelText: s['svcSlot']),
          items: [for (final m in {...slotChoices, _slot}.toList()..sort()) DropdownMenuItem(value: m, child: Text('$m ${s['svcMinutes']}'))],
          onChanged: (v) => setState(() => _slot = v ?? _slot),
        ),
        if (_error != null) ...[
          const SizedBox(height: ZSpace.md),
          Text(_error!, key: const Key('svc-error'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
        ],
        if (widget.existing != null) ...[
          const SizedBox(height: ZSpace.lg),
          Text(_active ? s['svcActiveHelp'] : s['svcInactiveHelp'], style: TextStyle(color: z.muted)),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton(key: const Key('svc-toggle'), onPressed: _sending ? null : _toggle, child: Text(_active ? s['svcDeactivate'] : s['svcActivate'])),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: FilledButton(key: const Key('svc-save'), onPressed: _sending ? null : _save, child: Text(s['svcSave']))),
      ),
    );
  }
}
