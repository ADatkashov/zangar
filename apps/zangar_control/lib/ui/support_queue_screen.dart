import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../shell/shell_layout.dart';
import '../support/support_api.dart';
import '../support/support_sla_api.dart';
import 'support_sla_queue.dart';
import 'access_denied_screen.dart';
import 'strings.dart';
import 'v2_list.dart';

import 'support_labels.dart';
import 'support_request_list.dart';
import 'support_reply_screen.dart';
import '../realtime/live.dart';
export 'support_reply_screen.dart' show SupportReplyScreen;
export 'support_labels.dart' show categoryLabel, supportBadge;

/// Support queue (ref 177): status segments with counts, search, category filter,
/// desktop table and mobile cards over the fetched list (server cap applies).
class SupportQueueScreen extends StatefulWidget {
  const SupportQueueScreen({
    super.key,
    required this.api,
    this.sla,
    this.onGoHome,
    this.onGoSettings,
    this.switcher,
  });

  /// On a phone, the chip that leads to the other queue of the section.
  final Widget? switcher;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;
  final SupportApi api;

  /// Server-side queue with SLA/assignment; defaults to the one derived from [api] (null: legacy client-side list).
  final SupportSlaApi? sla;

  @override
  State<SupportQueueScreen> createState() => _SupportQueueScreenState();
}

class _SupportQueueScreenState extends State<SupportQueueScreen> {
  static const _categories = ['order', 'payment', 'app', 'other'];

  List<SupportRequest>? _items;
  Object? _error;
  bool _loading = true;
  String _segment = 'all';
  String? _category;
  bool _moreOpen = false;
  String _query = '';
  final _search = TextEditingController();

  late final SupportSlaApi? _slaApi = widget.sla ?? supportSlaOf(widget.api);

  @override
  void initState() {
    super.initState();
    if (_slaApi == null) _load();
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

  /// With the SLA backend the queue below reads itself again.
  Future<void> _refreshLive() async {
    if (_slaApi != null) return;
    await silently(widget.api.list, (items) {
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
        _loading = false;
      });
    });
  }

  Future<void> _open(SupportRequest r) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupportReplyScreen(request: r, api: widget.api),
      ),
    );
    if (mounted) _load(); // the list always reflects the server
  }

  bool _visible(SupportRequest r) {
    if (_segment == 'open' && r.status != 'open') return false;
    if (_segment == 'answered' && r.status != 'answered') return false;
    if (_category != null && r.category != _category) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${r.orderNumber} ${r.serviceTitle} ${r.partnerName} ${r.message}'
        .toLowerCase()
        .contains(q);
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.support, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The V2 shell already names the section.
          if (!ShellTitle.above(context))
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
                        s['supTitle'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        s['supSubtitle'],
                        maxLines: sectionSubtitleLines(context),
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('support-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _slaApi != null || _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          Expanded(
            child: _slaApi != null
                ? SupportSlaQueue(switcher: widget.switcher, 
                    key: const Key('sla-queue'),
                    sla: _slaApi,
                    support: widget.api,
                    onGoHome: widget.onGoHome,
                    onGoSettings: widget.onGoSettings,
                  )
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
          key: const Key('support-forbidden'),
          onHome: widget.onGoHome,
          onSettings: widget.onGoSettings,
        );
      }
      return ZErrorState(
        key: const Key('support-error'),
        title: s['supportLoadFailed'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final all = _items ?? const <SupportRequest>[];
    final visible = [
      for (final r in all)
        if (_visible(r)) r,
    ];
    int countOf(String status) => all.where((r) => r.status == status).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V2SearchRow(
          search: TextField(
            key: const Key('support-search'),
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(hintText: s['supSearchHint'], prefixIcon: const Icon(Icons.search), isDense: true),
          ),
          toggleKey: const Key('sup-filters-toggle'),
          open: _moreOpen,
          onToggle: () => setState(() => _moreOpen = !_moreOpen),
          filtered: _category != null,
          trailing: [
            if (ShellTitle.above(context))
              IconButton(key: const Key('support-refresh'), tooltip: s['refresh'], onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh)),
          ],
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
                  ('all', 'supSegAll', all.length),
                  ('open', 'supSegOpen', countOf('open')),
                  ('answered', 'supSegAnswered', countOf('answered')),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: ZSpace.xs),
                    child: ChoiceChip(
                      key: Key('sup-seg-$id'),
                      label: Text('${s[labelKey]} ($count)'),
                      selected: _segment == id,
                      onSelected: (_) => setState(() => _segment = id),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_moreOpen)
          V2MorePanel(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.xs),
                child:
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: ZSpace.xs),
                      child: ChoiceChip(
                        key: const Key('sup-cat-all'),
                        label: Text(s['supAllCategories']),
                        selected: _category == null,
                        onSelected: (_) => setState(() => _category = null),
                      ),
                    ),
                    for (final c in _categories)
                      Padding(
                        padding: const EdgeInsets.only(right: ZSpace.xs),
                        child: ChoiceChip(
                          key: Key('sup-cat-$c'),
                          label: Text(categoryLabel(s, c)),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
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
          child: Text(
            s['supNoSlaNote'],
            key: const Key('support-sla-note'),
            maxLines: MediaQuery.textScalerOf(context).scale(16) > 22 ? 1 : 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: ZangarColors.of(context).muted),
          ),
        ),
            ],
          ),
        Expanded(
          child: visible.isEmpty
              ? ZEmptyState(
                  key: const Key('support-empty'),
                  title: s['supportEmptyTitle'],
                  message: s['supportEmptyBody'],
                  actionLabel: s['refresh'],
                  onAction: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SupportRequestList(items: visible, onOpen: _open),
                ),
        ),
      ],
    );
  }
}
