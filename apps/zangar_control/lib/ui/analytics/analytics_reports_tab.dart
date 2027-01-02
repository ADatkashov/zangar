import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_reports_api.dart';
import '../../catalog/catalog_api.dart';
import '../../partners/partners_api.dart';
import '../catalog/catalog_v31.dart' show V31Labelled;
import '../export_csv.dart' if (dart.library.js_interop) '../export_csv_web.dart';
import '../finance_v31.dart';
import '../people_v31.dart' show PCard;
import '../strings.dart';

const _types = ['orders', 'finance', 'business'];
const _groups = ['day', 'week', 'month'];

/// Report builder (frame 127:251109): filters on the left, the server preview and saved templates on the right.
class AnalyticsReportsTab extends StatefulWidget {
  const AnalyticsReportsTab({super.key, required this.api, this.catalog, this.partners});
  final AnalyticsReportsApi api;

  /// Fill the city, category and company filters; without them only «all» is offered.
  final CatalogApi? catalog;
  final PartnersApi? partners;

  @override
  State<AnalyticsReportsTab> createState() => _AnalyticsReportsTabState();
}

class _AnalyticsReportsTabState extends State<AnalyticsReportsTab> {
  String _type = 'orders';
  String _group = 'day';
  String _city = '';
  String _category = '';
  String _partner = '';
  late DateTime _to = DateUtils.dateOnly(DateTime.now());
  late DateTime _from = DateUtils.addDaysToDate(_to, -29);
  bool _paidOnly = false;
  bool _busy = false;
  String? _notice;
  Map<String, String> _cities = const {};
  Map<String, String> _categories = const {};
  Map<String, String> _companies = const {};
  String? _lang;
  final _nameController = TextEditingController();
  late Future<Map<String, dynamic>> _preview = _loadPreview();
  late Future<List<Map<String, dynamic>>> _templates = widget.api.templates();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (lang == _lang) return;
    _lang = lang;
    _loadFilters(lang);
  }

  /// A filter list that cannot be read leaves only «all»; the report itself does not depend on it.
  Future<void> _loadFilters(String lang) async {
    Future<void> read(Future<Map<String, String>> Function() load, void Function(Map<String, String>) set) async {
      try {
        final items = await load();
        if (mounted) setState(() => set(items));
      } catch (_) {}
    }

    final catalog = widget.catalog, partners = widget.partners;
    await Future.wait([
      if (catalog != null) ...[
        read(() async => {for (final c in await catalog.cities(lang)) c.slug: c.name}, (v) => _cities = v),
        read(() async => {for (final c in await catalog.categories()) c.id: c.title(lang)}, (v) => _categories = v),
      ],
      if (partners != null) read(() async => {for (final p in await partners.partners()) p.id: p.tradeName ?? p.name}, (v) => _companies = v),
    ]);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  ReportParams get _params => ReportParams(
    type: _type,
    from: _from,
    // The chosen last day is included.
    to: DateUtils.addDaysToDate(_to, 1),
    group: _group,
    city: _city.isEmpty ? null : _city,
    categoryId: _category.isEmpty ? null : _category,
    partnerId: _partner.isEmpty ? null : _partner,
    paidOnly: _paidOnly,
  );

  Future<Map<String, dynamic>> _loadPreview() => widget.api.preview(_params);

  void _refresh() => setState(() {
    _notice = null;
    _preview = _loadPreview();
  });

  void _apply(VoidCallback change) {
    change();
    _refresh();
  }

  Future<void> _export(Strings s) async {
    setState(() => _busy = true);
    try {
      final r = await widget.api.exportCsv(_params);
      await exportCsv(utf8.decode(r.bytes), filename: 'zangar-$_type-report.csv');
      if (!mounted) return;
      setState(() => _notice = r.truncated ? s['anaRepTruncated'] : s['anaRepExported']);
    } catch (_) {
      if (mounted) setState(() => _notice = s['anaRepExportFailed']);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveTemplate(Strings s) async {
    final c = _nameController;
    c.clear();
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(s['anaRepSave']),
        content: TextField(
          key: const Key('ana-rep-template-name'),
          controller: c,
          maxLength: 60,
          decoration: InputDecoration(labelText: s['anaRepTemplateName']),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(), child: Text(s['cancel'])),
          FilledButton(key: const Key('ana-rep-template-ok'), onPressed: () => Navigator.of(d).pop(c.text.trim()), child: Text(s['save'])),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await widget.api.saveTemplate(name, _params);
      if (mounted) {
        setState(() {
          _templates = widget.api.templates();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _notice = s['anaRepTemplateFailed']);
    }
  }

  Future<void> _pick({required bool from}) async {
    final now = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: from ? _from : _to,
      firstDate: from ? DateTime(now.year - 3) : _from,
      lastDate: from ? _to : now,
    );
    if (picked != null && mounted) _apply(() => from ? _from = picked : _to = picked);
  }

  Widget _select(String key, String label, String value, Map<String, String> items, ValueChanged<String> onChanged) => V31Labelled(
    label,
    child: DropdownButtonFormField<String>(
      key: Key(key),
      // A template may name a value that is no longer listed.
      initialValue: items.containsKey(value) ? value : null,
      isExpanded: true,
      items: [
        for (final e in items.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => v == null ? null : _apply(() => onChanged(v)),
    ),
  );

  Widget _date(String key, String label, DateTime value, VoidCallback onTap) => V31Labelled(
    label,
    child: InkWell(
      key: Key(key),
      onTap: onTap,
      child: InputDecorator(
        decoration: const InputDecoration(suffixIcon: Icon(Icons.calendar_today_outlined)),
        child: Text(value.toIso8601String().substring(0, 10)),
      ),
    ),
  );

  Widget _card(Widget child) => V31Surface(child: PCard(child: child));

  Widget _form(Strings s) {
    final z = ZangarColors.of(context);
    final all = {'': s['anaRepAll']};
    return _card(
      Column(
        key: const Key('ana-rep-form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['anaRepTitle'], style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          _select('ana-rep-type', s['anaRepType'], _type, {for (final t in _types) t: s['anaRep_$t']}, (v) => _type = v),
          Row(
            children: [
              Expanded(child: _date('ana-rep-from', s['anaRepFrom'], _from, () => _pick(from: true))),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: _date('ana-rep-to', s['anaRepTo'], _to, () => _pick(from: false))),
            ],
          ),
          _select('ana-rep-group', s['anaRepGrouping'], _group, {for (final g in _groups) g: s['anaGroup_$g']}, (v) => _group = v),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _select('ana-rep-city', s['anaRepCity'], _city, {...all, ..._cities}, (v) => _city = v)),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: _select('ana-rep-category', s['anaRepCategory'], _category, {...all, ..._categories}, (v) => _category = v)),
            ],
          ),
          _select('ana-rep-company', s['anaRepCompany'], _partner, {...all, ..._companies}, (v) => _partner = v),
          SwitchListTile(
            key: const Key('ana-rep-paid-only'),
            contentPadding: EdgeInsets.zero,
            title: Text(s['anaRepPaidOnly']),
            value: _paidOnly,
            onChanged: (v) => _apply(() => _paidOnly = v),
          ),
          FilledButton.icon(
            key: const Key('ana-rep-export'),
            onPressed: _busy ? null : () => _export(s),
            icon: const Icon(Icons.download_outlined),
            label: Text(s['anaRepExport']),
          ),
          const SizedBox(height: ZSpace.xs),
          OutlinedButton(key: const Key('ana-rep-save'), onPressed: () => _saveTemplate(s), child: Text(s['anaRepSave'])),
          const SizedBox(height: ZSpace.sm),
          Text(
            _notice ?? s['anaRepCap'],
            key: _notice == null ? null : const Key('ana-rep-notice'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted),
          ),
        ],
      ),
    );
  }

  /// `2026-12-24` reads «24» by day or week and «12» by month.
  String _bucket(Object? bucket) {
    final text = '$bucket';
    if (text.length < 10) return text;
    return _group == 'month' ? text.substring(5, 7) : text.substring(8, 10);
  }

  Widget _dynamics(Strings s) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['anaRepSeries'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          FutureBuilder<Map<String, dynamic>>(
            future: _preview,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const ZSkeleton(height: 160);
              if (snap.hasError || snap.data == null) {
                return ZErrorState(key: const Key('ana-rep-error'), title: s['dirFailed'], message: s['dirFailed'], retryLabel: s['retry'], onRetry: _refresh);
              }
              final series = [for (final m in (snap.data!['series'] as List? ?? const [])) (m as Map).cast<String, dynamic>()];
              final first = series.isEmpty ? null : (series.first['values'] as Map?)?.keys.firstOrNull;
              if (first == null) return Text(s['dashNoOrders'], key: const Key('ana-rep-empty'), style: t.bodyMedium);
              final values = [for (final p in series) ((p['values'] as Map)[first] as num?) ?? 0];
              final top = values.fold<num>(1, (a, b) => b > a ? b : a);
              return LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  key: const Key('ana-rep-series'),
                  scrollDirection: Axis.horizontal,
                  // A long period opens on its latest days; a short one spreads over the card.
                  reverse: true,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: box.maxWidth),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final (i, v) in values.indexed)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('$v', style: t.bodySmall?.copyWith(color: z.muted)),
                                const SizedBox(height: 4),
                                Container(
                                  width: 28,
                                  height: v <= 0 ? 2 : 120 * v / top,
                                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(12)),
                                ),
                                const SizedBox(height: 4),
                                Text(_bucket(series[i]['bucket']), style: t.bodySmall?.copyWith(color: z.muted)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _useTemplate(Map<String, dynamic> tpl) {
    final p = (tpl['params'] as Map?)?.cast<String, dynamic>() ?? const {};
    _apply(() {
      _type = _types.contains(tpl['type']) ? tpl['type'] as String : _type;
      _group = _groups.contains(p['group']) ? p['group'] as String : _group;
      _city = p['city'] as String? ?? '';
      _category = p['categoryId'] as String? ?? '';
      _partner = p['partnerId'] as String? ?? '';
      _paidOnly = p['paidOnly'] == true;
    });
  }

  Future<void> _deleteTemplate(Strings s, String id) async {
    try {
      await widget.api.deleteTemplate(id);
    } catch (_) {
      if (mounted) setState(() => _notice = s['anaRepTemplateFailed']);
    }
    if (mounted) {
      setState(() {
        _templates = widget.api.templates();
      });
    }
  }

  Widget _saved(Strings s) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['anaRepTemplates'], style: t.titleMedium),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _templates,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const ZSkeleton(height: 48);
              final list = snap.data;
              if (snap.hasError || list == null) {
                return TextButton(
                  key: const Key('ana-rep-templates-retry'),
                  onPressed: () => setState(() {
                    _templates = widget.api.templates();
                  }),
                  child: Text(s['retry']),
                );
              }
              if (list.isEmpty) {
                return Text(
                  s['anaRepNoTemplates'],
                  key: const Key('ana-rep-no-templates'),
                  style: t.bodySmall?.copyWith(color: z.muted),
                );
              }
              return Column(
                children: [
                  for (final tpl in list)
                    ListTile(
                      key: Key('ana-rep-template-${tpl['id']}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text('${tpl['name']}'),
                      onTap: () => _useTemplate(tpl),
                      trailing: TextButton(
                        key: Key('ana-rep-delete-${tpl['id']}'),
                        style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
                        onPressed: () => _deleteTemplate(s, '${tpl['id']}'),
                        child: Text(s['anaRepRemove']),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final side = [_dynamics(s), const SizedBox(height: ZSpace.md), _saved(s)];
        if (box.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _form(s),
              const SizedBox(height: ZSpace.md),
              ...side,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 380, child: _form(s)),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: side),
            ),
          ],
        );
      },
    );
  }
}
