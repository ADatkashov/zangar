import '../applications/applications_api.dart';
import '../applications/applications_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import '../partners/partners_api.dart';
import 'onboarding_screen.dart';
import 'strings.dart';

enum DirectoryPart { partners, applications, services, categories, clients }

/// Control's directory: partners (onboarding), the catalog of offers, categories and the clients who ordered.
class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key, required this.partners, this.catalog, this.applications, this.initialPart = DirectoryPart.partners});
  final PartnersApi partners;
  final CatalogApi? catalog;
  final ApplicationsApi? applications;

  /// Which directory part is shown first (sidebar sections Клиенты/Бизнес/Каталог open the
  /// same directory on their part; the remaining parts stay reachable in its switcher).
  final DirectoryPart initialPart;

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  late DirectoryPart _part = widget.initialPart;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final api = widget.catalog;
    if (api == null && widget.applications == null) return OnboardingScreen(key: const Key('tab-body-partners'), api: widget.partners);
    final label = {
      DirectoryPart.partners: s['tabPartners'],
      DirectoryPart.applications: s['applicationTitle'],
      DirectoryPart.services: s['dirServices'],
      DirectoryPart.categories: s['dirCategories'],
      DirectoryPart.clients: s['dirClients'],
    };
    return Column(key: const Key('tab-body-partners'), children: [
      SafeArea(
        bottom: false,
        child: SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
            children: [
              for (final p in DirectoryPart.values.where((item) => switch (item) {
                DirectoryPart.partners => true,
                DirectoryPart.applications => widget.applications != null,
                _ => api != null,
              }))
                Padding(
                  padding: const EdgeInsets.only(right: ZSpace.xs),
                  child: ChoiceChip(key: Key('dir-${p.name}'), label: Text(label[p]!), selected: _part == p, onSelected: (_) => setState(() => _part = p)),
                ),
            ],
          ),
        ),
      ),
      Expanded(
        child: switch (_part) {
          DirectoryPart.partners => OnboardingScreen(api: widget.partners),
          DirectoryPart.applications => ApplicationsScreen(api: widget.applications!),
          DirectoryPart.services => _ServicesView(api: api!),
          DirectoryPart.categories => _CategoriesView(api: api!),
          DirectoryPart.clients => _ClientsView(api: api!),
        },
      ),
    ]);
  }
}

/// Loads a list once, shows skeletons, an error with retry, or the empty state.
class _Loader<T> extends StatefulWidget {
  const _Loader({super.key, required this.load, required this.emptyTitle, required this.failedTitle, required this.builder});
  final Future<List<T>> Function() load;
  final String emptyTitle;
  final String failedTitle;
  final Widget Function(BuildContext, List<T>, Future<void> Function() reload) builder;

  @override
  State<_Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<_Loader<T>> {
  List<T>? _items;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _failed = false);
    try {
      final r = await widget.load();
      if (mounted) setState(() => _items = r);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final items = _items;
    if (_failed && items == null) {
      return ZStateView(key: const Key('dir-failed'), icon: Icons.cloud_off_outlined, title: widget.failedTitle, actionLabel: s['retry'], onAction: _reload);
    }
    if (items == null) {
      return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 10), child: ZSkeleton(height: 72))]);
    }
    if (items.isEmpty) return ZStateView(key: const Key('dir-empty'), icon: Icons.inbox_outlined, title: widget.emptyTitle);
    return widget.builder(context, items, _reload);
  }
}

class _ServicesView extends StatefulWidget {
  const _ServicesView({required this.api});
  final CatalogApi api;

  @override
  State<_ServicesView> createState() => _ServicesViewState();
}

class _ServicesViewState extends State<_ServicesView> {
  List<CatalogService>? _override;

  Future<void> _toggle(CatalogService c) async {
    final s = Strings.of(context);
    try {
      final r = await widget.api.setServiceActive(c.id, !c.active);
      if (mounted) setState(() => _override = r);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['dirActionFailed'])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return _Loader<CatalogService>(
      load: widget.api.services,
      emptyTitle: s['dirServicesEmpty'],
      failedTitle: s['dirFailed'],
      builder: (context, loaded, reload) {
        final items = _override ?? loaded;
        return RefreshIndicator(
          onRefresh: () async {
            _override = null;
            await reload();
          },
          child: ListView(key: const Key('services-list'), padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xl), children: [
            for (final c in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ZCard(
                  key: Key('service-${c.id}'),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.title, style: t.titleMedium),
                        Text('${c.partnerName} · ${c.city} · ${c.priceFrom} ₸', style: t.bodyMedium?.copyWith(color: z.muted)),
                      ]),
                    ),
                    Switch(key: Key('service-switch-${c.id}'), value: c.active, onChanged: (_) => _toggle(c)),
                  ]),
                ),
              ),
          ]),
        );
      },
    );
  }
}

class _CategoriesView extends StatefulWidget {
  const _CategoriesView({required this.api});
  final CatalogApi api;

  @override
  State<_CategoriesView> createState() => _CategoriesViewState();
}

class _CategoriesViewState extends State<_CategoriesView> {
  int _gen = 0;

  Future<void> _edit(Category? c) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CategorySheet(api: widget.api, category: c),
    );
    if (saved == true && mounted) setState(() => _gen++);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(key: const Key('category-add'), onPressed: () => _edit(null), icon: const Icon(Icons.add), label: Text(s['categoryAdd'])),
      body: _Loader<Category>(
        key: ValueKey(_gen),
        load: widget.api.categories,
        emptyTitle: s['dirCategoriesEmpty'],
        failedTitle: s['dirFailed'],
        builder: (context, items, reload) => ListView(key: const Key('categories-list'), padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, 96), children: [
          for (final c in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ZCard(
                key: Key('category-${c.id}'),
                onTap: () => _edit(c),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.title(s.lang), style: t.titleMedium),
                      Text('${c.titleRu} · ${c.titleKk} · ${c.titleEn}', style: t.bodySmall?.copyWith(color: z.muted)),
                    ]),
                  ),
                  if (!c.active) ZStatusBadge(kind: ZStatusKind.declined, label: s['categoryHidden']),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.api, this.category});
  final CatalogApi api;
  final Category? category;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late final _ru = TextEditingController(text: widget.category?.titleRu);
  late final _kk = TextEditingController(text: widget.category?.titleKk);
  late final _en = TextEditingController(text: widget.category?.titleEn);
  late bool _active = widget.category?.active ?? true;
  bool _busy = false;
  bool _error = false;

  @override
  void dispose() {
    _ru.dispose();
    _kk.dispose();
    _en.dispose();
    super.dispose();
  }

  bool get _valid => _ru.text.trim().isNotEmpty && _kk.text.trim().isNotEmpty && _en.text.trim().isNotEmpty;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      await widget.api.saveCategory(id: widget.category?.id, titleRu: _ru.text, titleKk: _kk.text, titleEn: _en.text, sortOrder: widget.category?.sortOrder ?? 100, active: _active);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.category == null ? s['categoryAdd'] : s['categoryEdit'], style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: ZSpace.sm),
          TextField(key: const Key('cat-ru'), controller: _ru, maxLength: 60, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s['categoryRu'])),
          TextField(key: const Key('cat-kk'), controller: _kk, maxLength: 60, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s['categoryKk'])),
          TextField(key: const Key('cat-en'), controller: _en, maxLength: 60, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s['categoryEn'])),
          SwitchListTile(key: const Key('cat-active'), contentPadding: EdgeInsets.zero, title: Text(s['categoryShown']), value: _active, onChanged: (v) => setState(() => _active = v)),
          if (_error) Text(s['dirActionFailed'], key: const Key('cat-error'), style: TextStyle(color: ZangarColors.of(context).danger)),
          const SizedBox(height: ZSpace.sm),
          FilledButton(key: const Key('cat-save'), onPressed: _valid && !_busy ? _save : null, child: Text(s['save'])),
        ]),
      ),
    );
  }
}

class _ClientsView extends StatelessWidget {
  const _ClientsView({required this.api});
  final CatalogApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    String p(int n) => n.toString().padLeft(2, '0');
    return _Loader<ClientRow>(
      load: api.clients,
      emptyTitle: s['dirClientsEmpty'],
      failedTitle: s['dirFailed'],
      builder: (context, items, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(key: const Key('clients-list'), padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xl), children: [
          for (final c in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ZCard(
                key: Key('client-${c.subject}'),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.displayName ?? s['clientNoName'], style: t.titleMedium),
                      Text(
                        c.lastOrderAt == null ? '' : '${s['clientLast']}: ${p(c.lastOrderAt!.day)}.${p(c.lastOrderAt!.month)}.${c.lastOrderAt!.year}',
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ]),
                  ),
                  Text('${c.orders}', key: Key('client-orders-${c.subject}'), style: t.titleLarge),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
