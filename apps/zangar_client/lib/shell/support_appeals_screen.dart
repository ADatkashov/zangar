import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../disputes/thread_screens.dart';
import '../ui/ref_colors.dart';
import '../ui/ref_widgets.dart' show RefGradientButton;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime;
import 'scope.dart';
import 'support_center.dart';
import 'support_create_screen.dart';
import 'support_layout.dart';
import '../ui/on_accent.dart';

enum _AppealsFilter { all, open, closed }

/// My appeals (ref 43): status-filter chips (counts from the real list) and appeal cards
/// opening the correspondence thread. There is no «in progress» state in the contract
/// (only answered or not), so that chip is honestly absent.
class SupportAppealsScreen extends StatefulWidget {
  const SupportAppealsScreen({super.key});

  @override
  State<SupportAppealsScreen> createState() => _SupportAppealsScreenState();
}

class _SupportAppealsScreenState extends State<SupportAppealsScreen> {
  _AppealsFilter _filter = _AppealsFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShellScope.of(context).support.load();
    });
  }

  Future<void> _openThread(SupportRequest r) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SupportThreadScreen(request: r)));
    // A reply in the thread reopens the request server-side; reload the mirrored status.
    if (mounted) ShellScope.of(context).support.load();
  }

  Future<void> _create() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SupportCreateScreen()));
    if (mounted) ShellScope.of(context).support.load();
  }

  Widget _chip(BuildContext context, {required Key key, required String label, int? count, required bool selected, required VoidCallback onTap}) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(u(60)),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: u(32), vertical: u(18)),
        decoration: BoxDecoration(color: selected ? c.accent : c.tile, borderRadius: BorderRadius.circular(u(60))),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: zHomeText(size: u(28), weight: FontWeight.w700, color: selected ? onAccent(context) : c.ink),
            ),
            if (count != null) ...[
              SizedBox(width: u(12)),
              Container(
                padding: EdgeInsets.symmetric(horizontal: u(14), vertical: u(4)),
                decoration: BoxDecoration(
                  color: selected ? Colors.white.withValues(alpha: 0.25) : c.card,
                  borderRadius: BorderRadius.circular(u(30)),
                ),
                child: Text(
                  '$count',
                  style: zHomeText(size: u(24), weight: FontWeight.w800, color: selected ? Colors.white : c.accent),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final center = ShellScope.of(context).support;
    return RealtimeRefresh(topics: const {RealtimeTopics.chat}, onRefresh: center.load, child: Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: supportScale(context, (context) {
          final u = context.hpx;
          return Column(
            children: [
              supportHeader(context, s['supportMine']),
              Expanded(
                child: ListenableBuilder(
                  listenable: center,
                  builder: (context, _) {
                    final items = center.items;
                    final openCount = items.where((r) => !r.answered).length;
                    final closedCount = items.length - openCount;
                    final filtered = [
                      for (final r in items)
                        if (_filter == _AppealsFilter.all || (_filter == _AppealsFilter.open) == !r.answered) r,
                    ];
                    return Column(
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(8)),
                          child: Row(
                            children: [
                              _chip(
                                context,
                                key: const Key('appeals-filter-all'),
                                label: s['homeAll'],
                                selected: _filter == _AppealsFilter.all,
                                onTap: () => setState(() => _filter = _AppealsFilter.all),
                              ),
                              SizedBox(width: u(16)),
                              _chip(
                                context,
                                key: const Key('appeals-filter-open'),
                                label: s['supportFilterOpen'],
                                count: openCount,
                                selected: _filter == _AppealsFilter.open,
                                onTap: () => setState(() => _filter = _AppealsFilter.open),
                              ),
                              SizedBox(width: u(16)),
                              _chip(
                                context,
                                key: const Key('appeals-filter-closed'),
                                label: s['supportFilterClosed'],
                                count: closedCount,
                                selected: _filter == _AppealsFilter.closed,
                                onTap: () => setState(() => _filter = _AppealsFilter.closed),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            key: const Key('support-appeals'),
                            padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                            children: [
                              if (center.loadFailed)
                                Padding(
                                  padding: EdgeInsets.only(bottom: u(24)),
                                  child: Text(
                                    s['supportListFailed'],
                                    key: const Key('support-list-failed'),
                                    style: zHomeText(size: u(28), color: refDanger),
                                  ),
                                ),
                              if (filtered.isEmpty && !center.loading)
                                Padding(
                                  padding: EdgeInsets.only(top: u(80)),
                                  child: Text(
                                    s['supportAppealsEmpty'],
                                    textAlign: TextAlign.center,
                                    style: zHomeText(size: u(29), color: c.hint),
                                  ),
                                ),
                              for (final r in filtered) ...[_appealCard(r), SizedBox(height: u(24))],
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                  child: RefGradientButton(
                    buttonKey: const Key('appeals-create'),
                    label: s['supportCreateTitle'],
                    icon: Icons.chat_bubble_outline_rounded,
                    onPressed: _create,
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    ));
  }

  Widget _appealCard(SupportRequest r) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final s = Strings.of(context);
    final shortId = '#${r.id.length > 8 ? r.id.substring(0, 8) : r.id}';
    return Container(
      key: Key('support-request-${r.id}'),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(22)),
        border: Border.all(color: c.cardBorder.withValues(alpha: 0.55)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(u(22)),
        onTap: () => _openThread(r),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: u(22), vertical: u(20)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: u(84),
                height: u(84),
                decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
                child: Icon(supportCategoryIcon(r.category), size: u(44), color: c.accent),
              ),
              SizedBox(width: u(20)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            shortId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: zHomeText(size: u(26), weight: FontWeight.w600, color: c.hint),
                          ),
                        ),
                        ZStatusBadge(
                          kind: r.answered ? ZStatusKind.success : ZStatusKind.confirmed,
                          label: r.answered ? s['supportAppealClosed'] : s['supportAppealOpen'],
                        ),
                      ],
                    ),
                    SizedBox(height: u(6)),
                    Text(
                      supportCategoryLabel(s, r.category),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2),
                    ),
                    SizedBox(height: u(6)),
                    Text(
                      r.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: zHomeText(size: u(26), color: c.hint, height: 1.25),
                    ),
                    SizedBox(height: u(8)),
                    Text(
                      '${formatDayShort(s.lang, r.createdAt)} ${r.createdAt.year}, ${formatTime(r.createdAt)}',
                      style: zHomeText(size: u(25), color: c.hint),
                    ),
                    if (r.reply != null) ...[
                      SizedBox(height: u(16)),
                      Divider(height: 1, color: c.cardBorder),
                      SizedBox(height: u(16)),
                      Text(
                        s['supportReply'],
                        style: zHomeText(size: u(26), weight: FontWeight.w700, color: c.ink),
                      ),
                      SizedBox(height: u(6)),
                      Text(
                        r.reply!,
                        key: Key('support-reply-${r.id}'),
                        style: zHomeText(size: u(28), color: c.ink, height: 1.35),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: u(12)),
              Padding(
                padding: EdgeInsets.only(top: u(8)),
                child: Icon(Icons.chevron_right_rounded, size: u(40), color: c.hint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
