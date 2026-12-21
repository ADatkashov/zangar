import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'service_deactivation.dart';
import 'service_photos.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';

class ServiceEditScreen extends StatefulWidget {
  const ServiceEditScreen({
    super.key,
    required this.api,
    this.existing,
    this.initialCategory,
    this.photoPicker,
    this.photoUploader,
  });
  final ServicesApi api;
  final OfferService? existing;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  /// Preselected category when the form is opened from a category list.
  final String? initialCategory;

  @override
  State<ServiceEditScreen> createState() => _ServiceEditScreenState();
}

class _ServiceEditScreenState extends State<ServiceEditScreen> {
  static const slotChoices = [15, 30, 45, 60, 90, 120, 180];
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _summary = TextEditingController(text: widget.existing?.summary);
  late final _price = TextEditingController(
    text: widget.existing?.priceFrom.toString(),
  );
  late final _master = TextEditingController(text: widget.existing?.masterName);
  late final _included = TextEditingController(
    text: widget.existing?.included.join('\n'),
  );
  late final _start = TextEditingController(
    text: widget.existing?.workStart ?? '09:00',
  );
  late final _end = TextEditingController(
    text: widget.existing?.workEnd ?? '20:00',
  );
  late int _slot = widget.existing?.slotMinutes ?? 60;
  late bool _active = widget.existing?.active ?? true;
  late String? _category =
      widget.existing?.categoryId ?? widget.initialCategory;
  List<ServiceCategory> _categories = const [];
  bool _sending = false;
  String? _error;
  Set<String> _invalid = {};

  ServiceStats? _stats;
  bool _statsFailed = false;

  @override
  void initState() {
    super.initState();
    widget.api
        .categories()
        .then((c) {
          if (mounted) setState(() => _categories = c);
        })
        .catchError((_) {
          // the category is optional: the form stays usable without the list
        });
    if (widget.existing != null) _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final stats = await widget.api.serviceStats(widget.existing!.id);
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _statsFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _statsFailed = true);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _summary,
      _price,
      _master,
      _included,
      _start,
      _end,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Server order counters of this service. Views/conversion are not tracked server-side,
  /// so only real booking counters are shown; a load failure never blocks saving the form.
  Widget _serviceStatsCard(Strings s) {
    final theme = Theme.of(context);
    if (_statsFailed) {
      return ZCard(
        key: const Key('service-stats'),
        child: Row(
          children: [
            Expanded(
              child: Text(
                s['serviceStatsFailed'],
                key: const Key('service-stats-failed'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: ZangarColors.of(context).danger,
                ),
              ),
            ),
            TextButton(
              key: const Key('service-stats-retry'),
              onPressed: _loadStats,
              child: Text(s['retry']),
            ),
          ],
        ),
      );
    }
    final stats = _stats;
    if (stats == null) {
      return const ZSkeleton(key: Key('service-stats-loading'), height: 120);
    }
    Widget metric(String label, int value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: ZSpace.sm),
          Text('$value', style: theme.textTheme.titleMedium),
        ],
      ),
    );
    return ZCard(
      key: const Key('service-stats'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['serviceStatsTitle'], style: theme.textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          metric(s['svcStatsTotal'], stats.ordersTotal),
          metric(s['activeOrders'], stats.activeOrders),
          metric(s['completedOrders'], stats.completedOrders),
          metric(s['orderTabCancelled'], stats.cancelledOrders),
          metric(s['sDeclined'], stats.declinedOrders),
        ],
      ),
    );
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
    final lines = [
      for (final l in _included.text.split('\n'))
        if (l.trim().isNotEmpty) l.trim(),
    ];
    final tooMany = lines.length > 12 || lines.any((l) => l.length > 120);
    if (tooMany) bad.add('included');
    setState(() => _invalid = bad);
    if (bad.isNotEmpty) return null;
    return OfferInput(
      title: _title.text,
      summary: _summary.text,
      priceFrom: price!,
      masterName: _master.text,
      included: lines,
      workStart: _start.text.trim(),
      workEnd: _end.text.trim(),
      slotMinutes: _slot,
      categoryId: _category,
    );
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
      OfferService? created;
      if (e == null) {
        created = await widget.api.create(input);
      } else {
        await widget.api.update(e.id, input);
      }
      // A freshly created service is handed back so the caller can confirm publication.
      if (mounted) nav.pop(created);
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
    // Hiding an active service is confirmed first; returning it to the catalog is not.
    if (_active && !await confirmDeactivateService(context, e)) return;
    if (!mounted || _sending) return;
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
    return UnsavedChangesGuard(controllers: [_title, _summary, _price, _master, _included, _start, _end], child: Scaffold(
      appBar: BizAppBar(
        title: Text(
          widget.existing == null ? s['svcAdd'] : s['svcEditingTitle'],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          ZSpace.md,
          ZSpace.sm,
          ZSpace.md,
          ZSpace.lg,
        ),
        children: [
          // Ref 42: photos first, then the editable fields.
          if (widget.existing != null) ...[
            ServicePhotosSection(
              api: widget.api,
              serviceId: widget.existing!.id,
              picker: widget.photoPicker,
              uploader: widget.photoUploader,
            ),
            const SizedBox(height: ZSpace.lg),
          ] else ...[
            Text(
              s['svcPhotosTitle'],
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: ZSpace.xs),
            Text(s['svcPhotosAfterCreate'], style: TextStyle(color: z.muted)),
            const SizedBox(height: ZSpace.md),
          ],
          TextField(
            key: const Key('svc-title'),
            controller: _title,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: s['svcName'],
              errorText: err('title', 'svcRequired'),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          if (_categories.isNotEmpty) ...[
            DropdownButtonFormField<String?>(
              key: const Key('svc-category'),
              initialValue: _categories.any((c) => c.id == _category)
                  ? _category
                  : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: s['svcCategory'],
                prefixIcon: const Icon(
                  Icons.layers_outlined,
                  color: Color(0xFF7025EF),
                ),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(s['svcNoCategory']),
                ),
                for (final c in _categories)
                  DropdownMenuItem<String?>(
                    value: c.id,
                    child: Text(c.title(s.lang)),
                  ),
              ],
              onChanged: (v) => setState(() => _category = v),
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          TextField(
            key: const Key('svc-summary'),
            controller: _summary,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: s['svcSummary'],
              errorText: err('summary', 'svcRequired'),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          // Ref 42: cost and duration side by side.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('svc-price'),
                  controller: _price,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: s['svcPrice'],
                    suffixText: '₸',
                    errorText: err('price', 'svcPriceInvalid'),
                  ),
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: const Key('svc-slot'),
                  initialValue: _slot,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s['svcSlot']),
                  items: [
                    for (final m in {...slotChoices, _slot}.toList()..sort())
                      DropdownMenuItem(
                        value: m,
                        child: Text(formatServiceDuration(s, m)),
                      ),
                  ],
                  onChanged: (v) => setState(() => _slot = v ?? _slot),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('svc-master'),
            controller: _master,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: s['svcMaster'],
              errorText: err('master', 'svcRequired'),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          TextField(
            key: const Key('svc-included'),
            controller: _included,
            minLines: 2,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: s['svcIncluded'],
              helperText: s['svcIncludedHelp'],
              errorText: err('included', 'svcIncludedInvalid'),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('svc-start'),
                  controller: _start,
                  keyboardType: TextInputType.datetime,
                  decoration: InputDecoration(
                    labelText: s['svcFromTime'],
                    errorText: err('start', 'svcTimeInvalid'),
                  ),
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: TextField(
                  key: const Key('svc-end'),
                  controller: _end,
                  keyboardType: TextInputType.datetime,
                  decoration: InputDecoration(
                    labelText: s['svcToTime'],
                    errorText: err('end', 'svcTimeInvalid'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          const SizedBox(height: ZSpace.lg),
          if (widget.existing != null) ...[_serviceStatsCard(s)],
          if (_error != null) ...[
            const SizedBox(height: ZSpace.md),
            Text(
              _error!,
              key: const Key('svc-error'),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: z.danger, fontWeight: FontWeight.w600),
            ),
          ],
          if (widget.existing != null) ...[
            const SizedBox(height: ZSpace.lg),
            Text(
              _active ? s['svcActiveHelp'] : s['svcInactiveHelp'],
              style: TextStyle(color: z.muted),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(
              key: const Key('svc-toggle'),
              onPressed: _sending ? null : _toggle,
              child: Text(_active ? s['svcDeactivate'] : s['svcActivate']),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: FilledButton(
            key: const Key('svc-save'),
            onPressed: _sending ? null : _save,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(s['svcSaveChanges']),
          ),
        ),
      ),
    ));
  }
}

final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
