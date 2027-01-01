import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../account/account_widgets.dart';
import '../disputes/thread_screens.dart';
import '../ui/strings.dart';
import '../ui/text_fit.dart';
import '../ui/strings_booking.dart' show formatDayShort;
import 'scope.dart';
import 'support_center.dart';
import 'support_create_screen.dart';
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

  Future<void> _create() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SupportCreateScreen()));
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
            footer: FilledButton(key: const Key('appeals-create'), onPressed: _create, child: Text(s['supportCreateTitle'])),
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
                Padding(padding: const EdgeInsets.only(top: 40), child: Text(s['supportAppealsEmpty'], textAlign: TextAlign.center))
              else
                for (final r in shown) _appeal(r),
            ],
          );
        },
      ),
    );
  }

  Widget _appeal(SupportRequest r) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        final s = Strings.of(context);
        final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
        return Card(
          key: Key('support-request-${r.id}'),
          margin: const EdgeInsets.only(bottom: 10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openThread(r),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                AccountGlyph(icon: r.answered ? Icons.chat_bubble_outline_rounded : Icons.schedule_rounded, color: z.ink),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(supportCategoryLabel(s, r.category), style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    Text('${r.answered ? s['supportAppealClosed'] : s['supportAppealOpen']} · ${formatDayShort(s.lang, r.createdAt)} ${r.createdAt.year}', style: muted),
                    Text(r.message, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                    if (r.reply case final reply?) Text(reply, key: Key('support-reply-${r.id}'), style: ZV31Text.body.copyWith(color: z.ink)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: z.inkMuted),
              ]),
            ),
          ),
        );
      });
}
