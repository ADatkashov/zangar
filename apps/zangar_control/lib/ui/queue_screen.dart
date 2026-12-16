import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import '../partners/partners_api.dart';
import 'access_denied_screen.dart';
import 'dispute_screen.dart';
import 'onboarding_screen.dart';
import 'strings.dart';

String reasonLabel(Strings s, String reason) => switch (reason) {
  'price' => s['reasonPrice'],
  'quality' => s['reasonQuality'],
  'no_show' => s['reasonNoShow'],
  'damage' => s['reasonDamage'],
  _ => s['reasonOther'],
};

(ZStatusKind, String) disputeBadge(Strings s, Dispute d) => switch (d.status) {
  DisputeStatus.resolved => (ZStatusKind.success, s['dspResolved']),
  DisputeStatus.rejected => (ZStatusKind.declined, s['dspRejected']),
  DisputeStatus.cancelled => (ZStatusKind.neutral, s['dspCancelled']),
  DisputeStatus.open => (ZStatusKind.pending, s['dspOpen']),
};

String _money(int amount) {
  final digits = '$amount';
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(' ');
    grouped.write(digits[i]);
  }
  return '$grouped ₸';
}

/// Disputes queue (ref 181): KPI counts, search, status segments and reason filter over
/// the fetched list, a desktop table and mobile cards. Counts are lower bounds at the
/// server cap (200) — the list endpoint has no total.
class QueueScreen extends StatefulWidget {
  const QueueScreen({
    super.key,
    required this.api,
    this.onSignOut,
    this.partners,
    this.onGoHome,
    this.onGoSettings,
  });
  final DisputesApi api;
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
  final _search = TextEditingController();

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

  Future<void> _open(Dispute d) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DisputeScreen(dispute: d, api: widget.api),
      ),
    );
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

  String _priceText(Strings s, Dispute d) {
    final amount = d.priceFrom;
    if (amount == null) return '—';
    final symbol = (d.currency ?? 'KZT') == 'KZT' ? '₸' : d.currency!;
    final grouped = _money(amount).replaceAll(' ₸', '');
    return d.priceType == 'from'
        ? '${s['priceFromPrefix']} $grouped $symbol'
        : '$grouped $symbol';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['queue'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        s['dspSubtitle'],
                        maxLines: 1,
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
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => OnboardingScreen(api: widget.partners!),
                      ),
                    ),
                    icon: const Icon(Icons.person_add_alt_1),
                  ),
                IconButton(
                  key: const Key('refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : _load,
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
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  Widget _kpi(String key, String label, int value, IconData icon, Color tint) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 196,
        child: ZCard(
          key: Key(key),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: t.bodySmall?.copyWith(color: z.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '$value',
                      style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            ZSpace.md,
            ZSpace.md,
            ZSpace.md,
            0,
          ),
          child: Row(
            children: [
              _kpi(
                'kpi-dsp-total',
                s['dspTotal'],
                all.length,
                Icons.inventory_2_outlined,
                const Color(0xFF7939E4),
              ),
              _kpi(
                'kpi-dsp-open',
                s['dspOpen'],
                countOf(DisputeStatus.open),
                Icons.flag_outlined,
                const Color(0xFF7939E4),
              ),
              _kpi(
                'kpi-dsp-resolved',
                s['dspResolved'],
                countOf(DisputeStatus.resolved),
                Icons.check_circle_outline,
                const Color(0xFF2FA46E),
              ),
              _kpi(
                'kpi-dsp-rejected',
                s['dspRejected'],
                countOf(DisputeStatus.rejected),
                Icons.cancel_outlined,
                ZangarColors.of(context).danger,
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
                  ('all', 'dspTotal', all.length),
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
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                        label: Text(s['dspThType']),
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
                      return wide ? _table(s, visible) : _cards(s, visible);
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

  Widget _table(Strings s, List<Dispute> items) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    Widget cell(
      String text,
      int flex, {
      FontWeight? weight,
      Color? color,
      TextAlign align = TextAlign.start,
    }) => Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: weight,
          color: color,
        ),
      ),
    );
    return ListView(
      key: const Key('disputes-table'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: ZSpace.sm,
          ),
          child: Row(
            children: [
              head(s['dspThNumber'], 14),
              head(s['dspThOrder'], 16),
              head(s['dspThCompany'], 26),
              head(s['dspThType'], 20),
              head(s['dspThCreated'], 20),
              head(s['dspThSum'], 14),
              head(s['tableStatus'], 18),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final d in items)
          InkWell(
            key: Key('dispute-${d.id}'),
            onTap: () => _open(d),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.sm,
                vertical: 10,
              ),
              child: Row(
                children: [
                  cell(
                    d.id.length > 8 ? d.id.substring(0, 8) : d.id,
                    14,
                    color: colors.muted,
                  ),
                  cell(
                    d.orderNumber.isEmpty ? d.bookingId : d.orderNumber,
                    16,
                    weight: FontWeight.w600,
                    color: colors.primary,
                  ),
                  Expanded(
                    flex: 26,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.partnerName.isEmpty ? '—' : d.partnerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                        if ((d.specialistName ?? '').isNotEmpty)
                          Text(
                            d.specialistName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  cell(reasonLabel(s, d.reason), 20),
                  cell(formatWhen(s.lang, d.createdAt), 20),
                  cell(_priceText(s, d), 14, weight: FontWeight.w600),
                  Expanded(
                    flex: 18,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: disputeBadge(s, d).$1,
                        label: disputeBadge(s, d).$2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('disputes-shown'),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
