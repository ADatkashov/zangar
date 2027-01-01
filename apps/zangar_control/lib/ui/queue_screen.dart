import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/dispute_cases_api.dart';
import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import '../partners/partners_api.dart';
import '../shell/shell_layout.dart';
import 'access_denied_screen.dart';
import 'dispute_presentation.dart';
import 'dispute_screen.dart';
import 'onboarding_screen.dart';
import 'ops/dispute_cases_view.dart';
import 'wired/derive.dart';
import 'kpi_tiles.dart';
import 'queue_parts.dart';
import 'strings.dart';
import 'control_palette.dart';
import '../realtime/live.dart';

export 'dispute_presentation.dart' show disputeBadge, reasonLabel;

/// Disputes queue (ref 181). With the dispute-case backend the queue is server-paged ([DisputeCasesView]); without it
/// (fakes) it filters the fetched list, where counts are lower bounds at the server cap (200).
class QueueScreen extends StatefulWidget {
  const QueueScreen({
    super.key,
    required this.api,
    this.onSignOut,
    this.partners,
    this.onGoHome,
    this.onGoSettings,
    this.cases,
    this.switcher,
  });

  /// On a phone, the chip that leads to the other queue of the section.
  final Widget? switcher;
  final DisputesApi api;

  /// Overrides the dispute-case client derived from [api] (tests).
  final DisputeCasesApi? cases;
  final PartnersApi? partners;

  /// Exits offered by the access-denied state (slot 005); null hides the button.
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  /// Shown as an app-bar action only when set (the shell keeps sign-out in the profile).
  final VoidCallback? onSignOut;

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  static const _reasons = ['price', 'quality', 'no_show', 'damage', 'other'];

  List<Dispute>? _items;
  Object? _error;
  bool _loading = true;
  String _segment = 'all';
  String _query = '';
  String? _reason;
  late final DisputeCasesApi? _cases = widget.cases ?? deriveDisputeCases(widget.api);
  int _reload = 0;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (_cases == null) _load();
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
      final items = await widget.api.list();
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

  /// With the case backend the server-paged list reads itself again.
  Future<void> _refreshLive() async {
    if (_cases != null) return;
    await silently(widget.api.list, (items) {
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
        _loading = false;
      });
    });
  }

  Future<void> _push(Dispute d) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => DisputeScreen(dispute: d, api: widget.api, cases: _cases),
    ),
  );

  Future<void> _open(Dispute d) async {
    await _push(d);
    if (mounted) _load(); // the list always reflects the server
  }

  bool _inSegment(Dispute d) => switch (_segment) {
    'open' => d.status == DisputeStatus.open,
    'resolved' => d.status == DisputeStatus.resolved,
    'rejected' => d.status == DisputeStatus.rejected,
    'cancelled' => d.status == DisputeStatus.cancelled,
    _ => true,
  };

  bool _matches(Dispute d) {
    if (_reason != null && d.reason != _reason) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay =
        '${d.orderNumber} ${d.bookingId} ${d.serviceTitle} ${d.partnerName} ${d.specialistName ?? ''} ${d.description}'
            .toLowerCase();
    return hay.contains(q);
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.disputes, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Under the shell's top bar the server-backed queue needs no heading of its own (Figma 127:245697).
          if (_cases == null || !ShellTitle.above(context))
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
                      Text(
                        s['dspListTitle'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        s['dspSubtitle'],
                        maxLines: sectionSubtitleLines(context),
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                if (widget.partners != null)
                  IconButton(
                    key: const Key('onboarding'),
                    tooltip: s['onboarding'],
                    onPressed: () => Navigator.of(context).push(OnboardingScreen.route(widget.partners!)),
                    icon: const Icon(Icons.person_add_alt_1),
                  ),
                IconButton(
                  key: const Key('refresh'),
                  tooltip: s['refresh'],
                  onPressed: _cases != null ? () => setState(() => _reload++) : (_loading ? null : _load),
                  icon: const Icon(Icons.refresh),
                ),
                if (widget.onSignOut != null)
                  IconButton(
                    key: const Key('sign-out'),
                    tooltip: s['signOut'],
                    onPressed: widget.onSignOut,
                    icon: const Icon(Icons.logout),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _cases != null
                ? DisputeCasesView(key: ValueKey(_reload), api: _cases, disputes: widget.api, onOpen: _push, switcher: widget.switcher)
                : _body(s),
          ),
        ],
      ),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _items == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    final e = _error;
    if (e != null && _items == null) {
      if (e is ControlApiException && e.forbidden) {
        return AccessDeniedScreen(
          key: const Key('forbidden'),
          onHome: widget.onGoHome,
          onSettings: widget.onGoSettings,
        );
      }
      return ZErrorState(
        key: const Key('queue-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final all = _items ?? const <Dispute>[];
    final visible = [
      for (final d in all)
        if (_inSegment(d) && _matches(d)) d,
    ];
    int countOf(DisputeStatus st) => all.where((d) => d.status == st).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.md,
            ZSpace.md,
            0,
          ),
          child: KpiGrid(
            tiles: [
              KpiTile(
                key: const Key('kpi-dsp-total'),
                label: s['dspTotal'],
                value: '${all.length}',
                icon: Icons.inventory_2_outlined,
                tint: controlViolet,
              ),
              KpiTile(
                key: const Key('kpi-dsp-open'),
                label: s['dspOpen'],
                value: '${countOf(DisputeStatus.open)}',
                icon: Icons.flag_outlined,
                tint: controlViolet,
              ),
              KpiTile(
                key: const Key('kpi-dsp-resolved'),
                label: s['dspResolved'],
                value: '${countOf(DisputeStatus.resolved)}',
                icon: Icons.check_circle_outline,
                tint: controlGreen,
              ),
              KpiTile(
                key: const Key('kpi-dsp-rejected'),
                label: s['dspRejected'],
                value: '${countOf(DisputeStatus.rejected)}',
                icon: Icons.cancel_outlined,
                tint: ZangarColors.of(context).danger,
              ),
            ],
          ),
        ),
        SizedBox(
          height: 50,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: ZSpace.md,
              vertical: ZSpace.xs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (id, labelKey, count) in <(String, String, int)>[
                  ('all', 'dspAllStatus', all.length),
                  ('open', 'dspOpen', countOf(DisputeStatus.open)),
                  ('resolved', 'dspResolved', countOf(DisputeStatus.resolved)),
                  ('rejected', 'dspRejected', countOf(DisputeStatus.rejected)),
                  (
                    'cancelled',
                    'dspCancelled',
                    countOf(DisputeStatus.cancelled),
                  ),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: ZSpace.xs),
                    child: ChoiceChip(
                      key: Key('seg-$id'),
                      label: Text('${s[labelKey]} ($count)'),
                      selected: _segment == id,
                      onSelected: (_) => setState(() => _segment = id),
                    ),
                  ),
              ],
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('disputes-search'),
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: s['dspSearchHint'],
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
              ),
              const SizedBox(height: ZSpace.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.xs),
                      child: ChoiceChip(
                        key: const Key('disputes-reason-all'),
                        label: Text(s['dspAllTypes']),
                        selected: _reason == null,
                        onSelected: (_) => setState(() => _reason = null),
                      ),
                    ),
                    for (final r in _reasons)
                      Padding(
                        padding: const EdgeInsets.only(right: ZSpace.xs),
                        child: ChoiceChip(
                          key: Key('disputes-reason-$r'),
                          label: Text(reasonLabel(s, r)),
                          selected: _reason == r,
                          onSelected: (_) => setState(() => _reason = r),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? ZEmptyState(
                  key: const Key('queue-empty'),
                  title: s['emptyTitle'],
                  message: s['emptyBody'],
                  actionLabel: s['refresh'],
                  onAction: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final wide =
                          bounds.maxWidth >= 700 &&
                          MediaQuery.textScalerOf(context).scale(16) <= 20;
                      return wide
                          ? DisputeTable(items: visible, onOpen: _open)
                          : _cards(s, visible);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _cards(Strings s, List<Dispute> items) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      key: const Key('disputes-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        if (i == items.length) {
          return Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('disputes-shown'),
            style: t.bodySmall,
          );
        }
        final d = items[i];
        final (kind, label) = disputeBadge(s, d);
        return ZCard(
          key: Key('dispute-${d.id}'),
          onTap: () => _open(d),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(reasonLabel(s, d.reason), style: t.titleMedium),
                  ZStatusBadge(kind: kind, label: label),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Text(d.description, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: ZSpace.xs),
              Text(
                [
                  if (d.orderNumber.isNotEmpty) d.orderNumber,
                  d.partnerName,
                  formatWhen(s.lang, d.createdAt),
                ].where((x) => x.isNotEmpty).join(' · '),
                style: TextStyle(color: z.muted),
              ),
            ],
          ),
        );
      },
    );
  }
}
