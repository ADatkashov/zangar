import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart' show Perm;
import '../../admin/access_scope.dart';
import '../../catalog/catalog_api.dart';
import '../../home/home_api.dart';
import '../../home/home_models.dart';
import '../../shell/unsaved_guard.dart';
import '../dispute_v31.dart' show v31Scope;
import '../localization/loc.dart';
import '../v31_tabs.dart' show v31PhoneWidth;
import 'block_card.dart';
import 'home_parts.dart';
import 'home_preview.dart';

/// Order, visibility, card count and period of the Home blocks, for the common layout or one city.
class BlocksTab extends StatefulWidget {
  const BlocksTab({super.key, required this.api, required this.catalog, required this.guard, this.onHome, this.onSettings, this.cityPick});
  final HomeManagementApi api;
  final CatalogApi catalog;

  /// Tells the shell that leaving the section would lose the draft.
  final SectionDraftGuard guard;
  final VoidCallback? onHome;
  final VoidCallback? onSettings;

  /// Receives the city selector, which the page shows beside its tabs.
  final ValueNotifier<CityPick?>? cityPick;

  @override
  State<BlocksTab> createState() => BlocksTabState();
}

class BlocksTabState extends State<BlocksTab> {
  List<CityAdminRow> _cities = const [];
  String? _city;
  HomeLayout? _layout;
  List<HomeBlock> _draft = const [];
  Object? _error;
  String? _saveError;
  bool _busy = false;
  int _generation = 0;

  bool get _dirty => _layout != null && !listEquals(_draft, _layout!.blocks);
  bool get _valid => _draft.every((b) => homePeriodValid(b.startsAt, b.endsAt));

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _cities.isEmpty) return;
      widget.cityPick?.value = CityPick(value: _city, cities: _cities, onChanged: _busy ? null : _selectCity);
    });
  }

  @override
  void initState() {
    super.initState();
    widget.guard
      ..isDirty = (() => _dirty)
      ..discard = (() => setState(() => _adopt(_layout!)));
    reload();
  }

  @override
  void dispose() {
    widget.guard
      ..isDirty = null
      ..discard = null;
    super.dispose();
  }

  void _adopt(HomeLayout layout) {
    _layout = layout;
    _draft = List.of(layout.blocks);
    _saveError = null;
    _generation++;
  }

  /// Reads the layout of the chosen city again, dropping the draft.
  Future<void> reload() async {
    final city = _city;
    setState(() {
      _error = null;
      _layout = null;
    });
    try {
      if (_cities.isEmpty) _cities = await widget.catalog.adminCities();
      final layout = await widget.api.layout(city: city);
      if (mounted && city == _city) setState(() => _adopt(layout));
    } on Object catch (e) {
      if (mounted && city == _city) setState(() => _error = e);
    }
  }

  Future<void> _selectCity(String? city) async {
    if (city == _city) return;
    if (_dirty && await confirmDiscard(context) != true) return;
    if (!mounted) return;
    _city = city;
    await reload();
  }

  void _move(int from, int to) => setState(() {
    final blocks = List.of(_draft);
    blocks.insert(to, blocks.removeAt(from));
    _draft = blocks;
  });

  void _change(int index, HomeBlock block) => setState(() => _draft = List.of(_draft)..[index] = block);

  Future<void> _write(Future<HomeLayout> Function() action) async {
    final l = Loc.of(context);
    setState(() {
      _busy = true;
      _saveError = null;
    });
    try {
      final layout = await action();
      if (!mounted) return;
      setState(() => _adopt(layout));
      homeSay(context, l['hmSaved']);
    } on Object catch (e) {
      if (mounted) {
        setState(() => _saveError = homeErrorText(l, e));
        homeSay(context, _saveError!);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final l = Loc.of(context);
    final city = _city!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l['hmResetTitle']),
        content: Text(l['hmResetBody']),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l['cancel'])),
          FilledButton(key: const Key('home-reset-confirm'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(l['hmReset'])),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _write(() async {
      await widget.api.resetLayout(city);
      return widget.api.layout(city: city);
    });
  }

  Widget _head(Loc l, HomeLayout? layout, bool editable) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!editable) ...[HomeNotice(l['hmReadOnly'], icon: Icons.lock_outline), const SizedBox(height: ZSpace.sm)],
      if (layout != null && _city != null) ...[
        HomeNotice(l[layout.overridden ? 'hmOwnLayout' : 'hmUsesCommon'], key: const Key('home-override-note')),
        if (layout.overridden && editable)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('home-reset'),
              onPressed: _busy ? null : _reset,
              icon: const Icon(Icons.restore),
              label: Text(l['hmReset']),
            ),
          ),
        const SizedBox(height: ZSpace.sm),
      ],
    ],
  );

  /// Save (or create the city layout) under the list.
  Widget _saveBar(Loc l, HomeLayout layout, {required bool wide}) {
    final creates = _city != null && !layout.overridden;
    final canSave = !_busy && _valid && (_dirty || creates);
    final z = ZV31.of(context);
    final save = FilledButton(
      key: const Key('home-save'),
      style: FilledButton.styleFrom(minimumSize: const Size(160, 48)),
      onPressed: canSave ? () => _write(() => widget.api.saveLayout(_draft, city: _city)) : null,
      child: Text(l[creates ? 'hmCreateCityLayout' : 'hmSave']),
    );
    final state = _saveError != null
        ? Text(_saveError!, key: const Key('home-save-error'), style: ZV31Text.caption.copyWith(color: z.dangerFg))
        : _dirty
        ? Text(l['hmUnsaved'], key: const Key('home-unsaved'), style: ZV31Text.caption.copyWith(color: z.inkMuted))
        : null;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: state),
          if (wide) Align(alignment: AlignmentDirectional.centerEnd, child: save) else save,
        ],
      ),
    );
  }

  /// One bordered card of rows on a wide screen, flat rows between dividers on a phone.
  Widget _row(int i, bool editable, bool wide) {
    final z = ZV31.of(context);
    final side = BorderSide(color: z.divider);
    final first = i == 0, last = i == _draft.length - 1;
    final r = Radius.circular(z.radiusCard);
    return DecoratedBox(
      key: ValueKey('${_draft[i].key}-$_generation'),
      decoration: BoxDecoration(
        color: z.surface,
        borderRadius: wide ? BorderRadius.vertical(top: first ? r : Radius.zero, bottom: last ? r : Radius.zero) : null,
        border: wide
            ? Border(left: side, right: side, bottom: side, top: first ? side : BorderSide.none)
            : Border(bottom: side),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: KeyedSubtree(
          key: Key('home-block-${_draft[i].key}'),
          child: BlockCard(
            block: _draft[i],
            index: i,
            count: _draft.length,
            editable: editable && !_busy,
            onChanged: (b) => _change(i, b),
            onMove: (by) => _move(i, i + by),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => v31Scope(_content);

  Widget _content(BuildContext context) {
    final l = Loc.of(context);
    final layout = _layout;
    final editable = AccessScope.can(context, Perm.catalogWrite);
    if (layout == null) {
      // A failed city read keeps the selector above, so another layout can still be opened.
      return HomePending(error: _error, onRetry: reload, onHome: widget.onHome, onSettings: widget.onSettings);
    }
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= v31PhoneWidth;
        final preview = box.maxWidth >= 1080 && MediaQuery.textScalerOf(context).scale(16) <= 20;
        final pad = wide ? 24.0 : 16.0;
        final editor = Column(
          children: [
            Flexible(
              child: ReorderableListView.builder(
                key: const Key('home-blocks'),
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                buildDefaultDragHandles: false,
                header: _head(l, layout, editable),
                itemCount: _draft.length,
                onReorderItem: _move,
                itemBuilder: (context, i) => _row(i, editable, wide),
              ),
            ),
            if (editable) _saveBar(l, layout, wide: wide),
          ],
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(pad, wide ? 16 : 8, pad, 0),
          child: !preview
              ? Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 880), child: editor),
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: editor),
                    const SizedBox(width: 16),
                    SizedBox(width: 360, child: HomePreview(blocks: _draft)),
                  ],
                ),
        );
      },
    );
  }
}
