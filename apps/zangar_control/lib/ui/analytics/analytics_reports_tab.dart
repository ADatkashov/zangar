import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_reports_api.dart';
import '../amount_format.dart';
import '../export_csv.dart' if (dart.library.js_interop) '../export_csv_web.dart';
import '../section_layout.dart';
import '../strings.dart';
import 'analytics_charts.dart';
import 'analytics_retention_tab.dart';

const _types = ['orders', 'finance', 'business'];
const _groups = ['day', 'week', 'month'];

/// Report builder (slot 096): server preview with previous-period values, server CSV, saved templates.
/// City/category/partner/status filters exist in the API but are not offered here yet.
class AnalyticsReportsTab extends StatefulWidget {
  const AnalyticsReportsTab({super.key, required this.api});
  final AnalyticsReportsApi api;

  @override
  State<AnalyticsReportsTab> createState() => _AnalyticsReportsTabState();
}

class _AnalyticsReportsTabState extends State<AnalyticsReportsTab> {
  String _type = 'orders';
  String _group = 'day';
  int _days = 30;
  bool _paidOnly = false;
  bool _busy = false;
  String? _notice;
  final _nameController = TextEditingController();
  late Future<Map<String, dynamic>> _preview = _loadPreview();
  late Future<List<Map<String, dynamic>>> _templates = widget.api.templates();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  ReportParams get _params {
    final to = DateTime.now();
    return ReportParams(
      type: _type,
      from: to.subtract(Duration(days: _days)),
      to: to,
      group: _group,
      paidOnly: _paidOnly,
    );
  }

  Future<Map<String, dynamic>> _loadPreview() => widget.api.preview(_params);

  void _refresh() => setState(() {
    _notice = null;
    _preview = _loadPreview();
  });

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
          FilledButton(
            key: const Key('ana-rep-template-ok'),
            onPressed: () => Navigator.of(d).pop(c.text.trim()),
            child: Text(s['save']),
          ),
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

  String _value(String key, num v) => key.endsWith('Tenge') ? formatTenge(v.toInt()) : '$v';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: ZSpace.xs,
          children: [
            for (final ty in _types)
              ChoiceChip(
                key: Key('ana-rep-type-$ty'),
                label: Text(s['anaRep_$ty']),
                selected: _type == ty,
                onSelected: (_) => setState(() {
                  _type = ty;
                  _refresh();
                }),
              ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        anaPeriodChips(
          context,
          s,
          _days,
          (d) => setState(() {
            _days = d;
            _refresh();
          }),
        ),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          spacing: ZSpace.xs,
          children: [
            for (final g in _groups)
              ChoiceChip(
                key: Key('ana-rep-group-$g'),
                label: Text(s['anaGroup_$g']),
                selected: _group == g,
                onSelected: (_) => setState(() {
                  _group = g;
                  _refresh();
                }),
              ),
          ],
        ),
        SwitchListTile(
          key: const Key('ana-rep-paid-only'),
          contentPadding: EdgeInsets.zero,
          title: Text(s['anaRepPaidOnly']),
          value: _paidOnly,
          onChanged: (v) => setState(() {
            _paidOnly = v;
            _refresh();
          }),
        ),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const Key('ana-rep-export'),
                onPressed: _busy ? null : () => _export(s),
                icon: const Icon(Icons.download_outlined),
                label: Text(s['anaRepExport']),
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('ana-rep-save'),
                onPressed: () => _saveTemplate(s),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: Text(s['anaRepSave']),
              ),
            ),
          ],
        ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: Text(
              _notice!,
              key: const Key('ana-rep-notice'),
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ),
        const SizedBox(height: ZSpace.md),
        FutureBuilder<Map<String, dynamic>>(
          future: _preview,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const ZSkeleton(height: 160);
            if (snap.hasError || snap.data == null) {
              return ZErrorState(
                key: const Key('ana-rep-error'),
                title: s['dirFailed'],
                message: s['dirFailed'],
                retryLabel: s['retry'],
                onRetry: _refresh,
              );
            }
            final metrics = [
              for (final m in (snap.data!['metrics'] as List? ?? const [])) (m as Map).cast<String, dynamic>(),
            ];
            final series = [
              for (final m in (snap.data!['series'] as List? ?? const [])) (m as Map).cast<String, dynamic>(),
            ];
            final firstKey = series.isEmpty ? null : ((series.first['values'] as Map?)?.keys.firstOrNull as String?);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (metrics.isEmpty)
                  Text(s['dashNoOrders'], key: const Key('ana-rep-empty'), style: t.bodyMedium)
                else
                  KpiStrip(
                    children: [
                      for (final m in metrics)
                        anaKpi(
                          context,
                          'kpi-rep-m-${m['key']}',
                          s['anaM_${m['key']}'] == 'anaM_${m['key']}' ? '${m['key']}' : s['anaM_${m['key']}'],
                          '${_value('${m['key']}', (m['value'] as num?) ?? 0)}\n${_delta(s, (m['value'] as num?) ?? 0, (m['previous'] as num?) ?? 0)}',
                          Icons.insights_outlined,
                          anaViolet,
                        ),
                    ],
                  ),
                const SizedBox(height: ZSpace.md),
                if (firstKey != null)
                  ZCard(
                    key: const Key('ana-rep-series'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s['anaM_$firstKey'] == 'anaM_$firstKey' ? firstKey : s['anaM_$firstKey'],
                          style: t.titleMedium,
                        ),
                        const SizedBox(height: ZSpace.md),
                        Semantics(
                          label: s['anaRepSeries'],
                          excludeSemantics: true,
                          child: SizedBox(
                            height: 120,
                            child: CustomPaint(
                              painter: AreaPainter([
                                for (final p in series) (((p['values'] as Map)[firstKey]) as num?)?.toInt() ?? 0,
                              ]),
                              size: Size.infinite,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: ZSpace.md),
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
                    subtitle: Text(s['anaRep_${tpl['type']}']),
                    onTap: () {
                      final p = (tpl['params'] as Map?)?.cast<String, dynamic>() ?? const {};
                      setState(() {
                        _type = _types.contains(tpl['type']) ? tpl['type'] as String : _type;
                        _group = _groups.contains(p['group']) ? p['group'] as String : _group;
                        _paidOnly = p['paidOnly'] == true;
                        _refresh();
                      });
                    },
                    trailing: IconButton(
                      tooltip: s['anaRepDelete'],
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        try {
                          await widget.api.deleteTemplate('${tpl['id']}');
                        } catch (_) {
                          if (mounted) setState(() => _notice = s['anaRepTemplateFailed']);
                        }
                        if (mounted) {
                          setState(() {
                            _templates = widget.api.templates();
                          });
                        }
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  /// Change against the previous equal period; a zero base has no percentage.
  String _delta(Strings s, num value, num previous) {
    if (previous == 0) return '${s['anaVsPrev']}: —';
    final pct = (value - previous) * 100 / previous;
    return '${s['anaVsPrev']}: ${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%';
  }
}
