import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart' show Perm;
import '../../admin/access_scope.dart';
import '../../catalog/catalog_api.dart';
import '../form_page.dart';
import '../localization/loc.dart';
import 'home_parts.dart';

/// Dictionaries the collection and offer screens need.
typedef HomeDirectory = ({List<CityAdminRow> cities, List<CatalogService> services});

/// Keeps a form's draft check reachable for the unsaved-changes guard of its page.
class DirtyProbe {
  bool Function()? check;
  bool call() => check?.call() ?? false;
}

/// List tab with its own load, error and empty states and a create button; items open a full-page form.
class HomeListTab<T> extends StatefulWidget {
  const HomeListTab({
    super.key,
    required this.catalog,
    required this.load,
    required this.createLabel,
    required this.emptyLabel,
    required this.itemBuilder,
    required this.formBuilder,
    this.header,
    this.onHome,
    this.onSettings,
  });

  final CatalogApi catalog;
  final Future<List<T>> Function() load;
  final String createLabel;
  final String emptyLabel;
  final Widget? header;

  /// [onOpen] is null when the operator may not edit.
  final Widget Function(BuildContext context, T item, HomeDirectory directory, VoidCallback? onOpen) itemBuilder;
  final Widget Function(T? item, HomeDirectory directory, DirtyProbe probe) formBuilder;
  final VoidCallback? onHome;
  final VoidCallback? onSettings;

  @override
  State<HomeListTab<T>> createState() => HomeListTabState<T>();
}

class HomeListTabState<T> extends State<HomeListTab<T>> {
  List<T>? _items;
  HomeDirectory? _directory;
  Object? _error;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() => _error = null);
    try {
      final items = await widget.load();
      final cities = await widget.catalog.adminCities();
      final services = await widget.catalog.services();
      if (!mounted) return;
      setState(() {
        _items = items;
        _directory = (cities: cities, services: services);
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _items = null;
          _error = e;
        });
      }
    }
  }

  Future<void> _open(T? item) async {
    final probe = DirtyProbe();
    final saved = await pushFormPage(context, widget.formBuilder(item, _directory!, probe), isDirty: probe.call);
    if (saved == true && mounted) {
      homeSay(context, Loc.of(context)['hmSaved']);
      await reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items == null) {
      return HomePending(error: _error, onRetry: reload, onHome: widget.onHome, onSettings: widget.onSettings);
    }
    final editable = AccessScope.can(context, Perm.catalogWrite);
    return RefreshIndicator(
      onRefresh: reload,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = box.maxWidth > 792 ? (box.maxWidth - 760) / 2 : ZSpace.md;
          return ListView(
            key: const Key('home-list'),
            padding: EdgeInsets.fromLTRB(side, ZSpace.md, side, ZSpace.md),
            children: [
              if (widget.header != null) ...[widget.header!, const SizedBox(height: ZSpace.sm)],
              if (!editable)
                HomeNotice(Loc.of(context)['hmReadOnly'], icon: Icons.lock_outline)
              else
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: const Key('home-create'),
                    style: FilledButton.styleFrom(minimumSize: const Size(0, ZSpace.minTarget)),
                    onPressed: () => _open(null),
                    icon: const Icon(Icons.add),
                    label: Text(widget.createLabel),
                  ),
                ),
              const SizedBox(height: ZSpace.sm),
              if (items.isEmpty)
                SizedBox(height: 280, child: ZEmptyState(key: const Key('home-empty'), title: widget.emptyLabel)),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: ZSpace.sm),
                  child: widget.itemBuilder(context, item, _directory!, editable ? () => _open(item) : null),
                ),
            ],
          );
        },
      ),
    );
  }
}
