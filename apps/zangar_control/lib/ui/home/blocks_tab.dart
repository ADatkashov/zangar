import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart' show Perm;
import '../../admin/access_scope.dart';
import '../../catalog/catalog_api.dart';
import '../../home/home_api.dart';
import '../../home/home_models.dart';
import '../../shell/unsaved_guard.dart';
import '../localization/loc.dart';
import 'block_card.dart';
import 'home_parts.dart';

/// Order, visibility, card count and period of the Home blocks, for the common layout or one city.
class BlocksTab extends StatefulWidget {
  const BlocksTab({super.key, required this.api, required this.catalog, required this.guard, this.onHome, this.onSettings});
  final HomeManagementApi api;
  final CatalogApi catalog;

  /// Tells the shell that leaving the section would lose the draft.
  final SectionDraftGuard guard;
  final VoidCallback? onHome;
  final VoidCallback? onSettings;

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
      HomeCityField(
        key: const Key('home-city'),
        value: _city,
        cities: _cities,
        nullLabel: l['hmCommonLayout'],
        onChanged: _busy ? null : _selectCity,
      ),
      if (!editable) ...[const SizedBox(height: ZSpace.sm), HomeNotice(l['hmReadOnly'], icon: Icons.lock_outline)],
      if (layout != null && _city != null) ...[
        const SizedBox(height: ZSpace.sm),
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
      ],
      const SizedBox(height: ZSpace.sm),
    ],
  );

  Widget _saveBar(Loc l, HomeLayout layout) {
    final creates = _city != null && !layout.overridden;
    final canSave = !_busy && _valid && (_dirty || creates);
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: ZangarColors.of(context).outline))),
      padding: const EdgeInsets.all(ZSpace.sm),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_saveError != null)
              Text(_saveError!, key: const Key('home-save-error'), style: TextStyle(color: ZangarColors.of(context).danger))
            else if (_dirty)
              Text(l['hmUnsaved'], key: const Key('home-unsaved'), style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: ZSpace.xs),
            FilledButton(
              key: const Key('home-save'),
              onPressed: canSave ? () => _write(() => widget.api.saveLayout(_draft, city: _city)) : null,
              child: Text(l[creates ? 'hmCreateCityLayout' : 'hmSave']),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final layout = _layout;
    final editable = AccessScope.can(context, Perm.catalogWrite);
    if (layout == null) {
      final pending = HomePending(error: _error, onRetry: reload, onHome: widget.onHome, onSettings: widget.onSettings);
      // A failed city read keeps the selector, so another layout can still be opened.
      if (_cities.isEmpty) return pending;
      return Column(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0), child: _head(l, null, editable)),
          Expanded(child: pending),
        ],
      );
    }
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final side = box.maxWidth > 792 ? (box.maxWidth - 760) / 2 : ZSpace.md;
              return ReorderableListView.builder(
                key: const Key('home-blocks'),
                padding: EdgeInsets.fromLTRB(side, ZSpace.md, side, ZSpace.md),
                buildDefaultDragHandles: false,
                header: _head(l, layout, editable),
                itemCount: _draft.length,
                onReorderItem: _move,
                itemBuilder: (context, i) => Padding(
                  key: ValueKey('${_draft[i].key}-$_generation'),
                  padding: const EdgeInsets.only(bottom: ZSpace.sm),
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
            },
          ),
        ),
        if (editable) _saveBar(l, layout),
      ],
    );
  }
}
