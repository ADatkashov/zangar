import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../disputes/models.dart' show ControlApiException;
import '../partners/performance.dart';
import 'performance_screen.dart';
import 'access_denied_screen.dart';
import 'strings.dart';
import 'specialist_history.dart';
import 'specialist_list_views.dart';
import 'specialist_profile.dart';
import '../shell/control_backends.dart';
import '../shell/shell_layout.dart';
import 'admins/admin_parts.dart' show TopTab;
import 'localization/wire_strings.dart';
import 'specialist_requests_view.dart';
import 'specialist_services_view.dart';
import '../realtime/live.dart';

/// Specialists section (slots 026, 028-029, 033-034): global list across all
/// partner tenants with search/link filters; a row opens the specialist dialog
/// with the existing verification, restriction and Pro-account linking actions.
/// Not faked: the onboarding-applications queue (slot 027 — specialists are
/// created by partners, there is no application entity/endpoint), specialist
/// services (032), and
/// availability control (035 — Pro self-service).
class SpecialistsScreen extends StatefulWidget {
  const SpecialistsScreen({
    super.key,
    required this.api,
    this.orders,
    this.onGoHome,
    this.onGoSettings,
  });
  final PartnersApi api;
  final ControlOrdersApi? orders;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<SpecialistsScreen> createState() => _SpecialistsScreenState();
}

class _SpecialistsScreenState extends State<SpecialistsScreen> {
  List<GlobalSpecialist>? _items;
  Object? _error;
  bool _loading = true;
  String _query = '';
  int _linkFilter = 0; // 0 all, 1 linked, 2 unlinked
  final _search = TextEditingController();
  int _tab = 0; // 0 specialists, 1 connection requests (027), 2 specialist services (032)

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.controlSpecialists();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) {
          _items = null;
        }
        _error = e;
        _loading = false;
      });
    }
  }

  bool _matches(GlobalSpecialist g) {
    if (_linkFilter == 1 && !g.linked) return false;
    if (_linkFilter == 2 && g.linked) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${g.name} ${g.partnerName} ${g.phone ?? ''} ${g.specialtyRu ?? ''} ${g.specialtyKk ?? ''} ${g.specialtyEn ?? ''}'
        .toLowerCase()
        .contains(q);
  }

  GlobalSpecialist? _historyFor;
  GlobalSpecialist? _performanceFor;

  Future<void> _showFacts(GlobalSpecialist g) async {
    final result = await Navigator.of(context).push<SpecialistProfileExit>(
      MaterialPageRoute(
        settings: RouteSettings(name: 'dest:specialist:${g.id}'),
        builder: (_) => SpecialistProfileScreen(
          api: widget.api,
          orders: widget.orders,
          profileApi: ControlBackends.maybeOf(context)?.specialistProfile,
          initial: g,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _historyFor = result?.rating == false ? result?.person : null;
      _performanceFor = result?.rating == true ? result?.person : null;
    });
    await _load();
  }

  Future<void> _refreshLive() => silently(widget.api.controlSpecialists, (items) {
    if (!mounted) return;
    setState(() {
      _items = items;
      _error = null;
      _loading = false;
    });
  });

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.specialists, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final person = _performanceFor;
    if (person != null) {
      return PerformanceScreen(
        api: widget.api as PerformanceApi,
        id: person.id,
        specialist: true,
        name: person.name,
        subtitle: person.partnerName,
        onBack: () => setState(() => _performanceFor = null),
        onProfile: () => _showFacts(person),
      );
    }
    final specialist = _historyFor;
    if (specialist != null && widget.orders != null) {
      return SpecialistHistory(
        specialist: specialist,
        api: widget.orders!,
        onBack: () => setState(() => _historyFor = null),
      );
    }
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final all = _items;
    final hub = ControlBackends.maybeOf(context)?.specialistRequests;
    final visible = [
      for (final g in all ?? const <GlobalSpecialist>[])
        if (_matches(g)) g,
    ];
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.md,
              ZSpace.md,
              0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isShellCompact(context))
                        Text(
                          s['tabSpecialists'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      Text(
                        s['spSubtitle'],
                        key: const Key('sp-subtitle'),
                        maxLines: sectionSubtitleLines(context),
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('sp-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          if (hub != null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
              child: Row(
                children: [
                  for (final (i, key) in [(0, 'spTabList'), (1, 'spTabRequests'), (2, 'spTabServices')])
                    TopTab(label: WireStrings.of(context)[key], selected: _tab == i, onTap: () => setState(() => _tab = i)),
                ],
              ),
            ),
          Expanded(
            child: hub != null && _tab == 1
                ? SpecialistRequestsView(key: const Key('sp-requests'), api: hub)
                : hub != null && _tab == 2
                ? SpecialistServicesView(key: const Key('sp-services'), api: hub)
                : _loading && all == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(
                          padding: EdgeInsets.only(bottom: ZSpace.md),
                          child: ZSkeleton(height: 72),
                        ),
                    ],
                  )
                : (_error != null && all == null)
                ? _errorBody(s)
                : _listBody(s, all ?? const [], visible),
          ),
        ],
      ),
    );
  }

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(
        key: const Key('forbidden'),
        onHome: widget.onGoHome,
        onSettings: widget.onGoSettings,
      );
    }
    return ZErrorState(
      key: const Key('sp-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: _load,
    );
  }

  Widget _listBody(
    Strings s,
    List<GlobalSpecialist> all,
    List<GlobalSpecialist> visible,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpecialistKpiRow(all: all, compact: isShellCompact(context)),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.sm,
            ZSpace.md,
            0,
          ),
          child: TextField(
            key: const Key('sp-search'),
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: s['spSearchHint'],
              prefixIcon: const Icon(Icons.search),
              isDense: true,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.xs,
            ZSpace.md,
            ZSpace.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _chip(
                'sp-filter-all',
                s['spAll'],
                _linkFilter == 0,
                () => setState(() => _linkFilter = 0),
              ),
              _chip(
                'sp-filter-linked',
                s['spLinkedYes'],
                _linkFilter == 1,
                () => setState(() => _linkFilter = 1),
              ),
              _chip(
                'sp-filter-unlinked',
                s['spLinkedNo'],
                _linkFilter == 2,
                () => setState(() => _linkFilter = 2),
              ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? ZEmptyState(key: const Key('sp-empty'), title: s['spEmpty'])
              : RefreshIndicator(
                  onRefresh: _load,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final wide =
                          bounds.maxWidth >= 700 &&
                          MediaQuery.textScalerOf(context).scale(16) <= 20;
                      return wide
                          ? SpecialistTable(items: visible, onOpen: _showFacts)
                          : SpecialistCards(items: visible, onOpen: _showFacts);
                    },
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            0,
            ZSpace.md,
            ZSpace.sm,
          ),
          child: Text(
            '${s['ordersShown']}: ${visible.length}',
            key: const Key('sp-shown'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _chip(String key, String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.xs),
      child: ChoiceChip(
        key: Key(key),
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}
