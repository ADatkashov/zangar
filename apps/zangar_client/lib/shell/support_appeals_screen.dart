import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../account/account_widgets.dart';
import '../disputes/thread_screens.dart';
import '../orders/card_date.dart' show cardDay;
import '../ui/strings.dart';
import '../ui/text_fit.dart';
import 'scope.dart';
import 'support_center.dart';
import 'support_layout.dart';

/// My appeals (V3.1 127:104551): open and closed, each row opening the correspondence thread. The contract has
/// only answered or not, so that is what the two segments are.
class SupportAppealsScreen extends StatefulWidget {
  const SupportAppealsScreen({super.key});

  @override
  State<SupportAppealsScreen> createState() => _SupportAppealsScreenState();
}

class _SupportAppealsScreenState extends State<SupportAppealsScreen> {
  bool _closed = false;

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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final center = ShellScope.of(context).support;
    return RealtimeRefresh(
      topics: const {RealtimeTopics.chat},
      onRefresh: center.load,
      child: ListenableBuilder(
        listenable: center,
        builder: (context, _) {
          final shown = [for (final r in center.items) if (r.answered == _closed) r];
          return AccountPage(
            title: s['supportMine'],
            backLabel: s['detailsBack'],
            listKey: const Key('support-appeals'),
            children: [
              LayoutBuilder(builder: (context, box) => SegmentedButton<bool>(
                showSelectedIcon: false,
                // 26: the segment's padding and border.
                direction: wordsFit(context, [s['supportFilterOpen'], s['supportFilterClosed']], ZV31Text.label, box.maxWidth / 2 - 26) ? Axis.horizontal : Axis.vertical,
                segments: [
                  ButtonSegment(value: false, label: Text(s['supportFilterOpen'], key: const Key('appeals-filter-open'))),
                  ButtonSegment(value: true, label: Text(s['supportFilterClosed'], key: const Key('appeals-filter-closed'))),
                ],
                selected: {_closed},
                onSelectionChanged: (v) => setState(() => _closed = v.single),
              )),
              const SizedBox(height: 10),
              if (center.loadFailed) Text(s['supportListFailed'], key: const Key('support-list-failed'), style: ZV31Text.body.copyWith(color: ZV31.of(context).dangerFg)),
              if (shown.isEmpty && !center.loading)
                _empty(s)
              else if (shown.isNotEmpty)
                AccountCard(children: [for (final r in shown) _appeal(r)]),
            ],
          );
        },
      ),
    );
  }

  Widget _empty(Strings s) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        return Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Column(children: [
            Text(s[_closed ? 'supportClosedEmptyTitle' : 'supportAppealsEmpty'], textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
            if (_closed) ...[const SizedBox(height: 8), Text(s['supportClosedEmptyBody'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted))],
          ]),
        );
      });

  Widget _appeal(SupportRequest r) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final now = CityTime.now();
        final at = r.createdAt;
        final today = at.year == now.year && at.month == now.month && at.day == now.day;
        final day = today ? s['coToday'].toLowerCase() : '${cardDay(s.lang, at)}${at.year == now.year ? '' : ' ${at.year}'}';
        return AccountRow(
          key: Key('support-request-${r.id}'),
          icon: r.answered ? Icons.chat_bubble_outline_rounded : Icons.schedule_rounded,
          label: supportCategoryLabel(s, r.category),
          value: '${r.answered ? s['supportRowAnswered'] : s['supportRowAwaiting']} · $day',
          onTap: () => _openThread(r),
        );
      });
}
