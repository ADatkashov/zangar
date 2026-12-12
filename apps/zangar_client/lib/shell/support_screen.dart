import 'package:material_ui/material_ui.dart';

import '../disputes/thread_screens.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatTime;
import '../ui/theme.dart';
import 'scope.dart';
import 'support_center.dart';

/// Answers to common questions plus real support requests: the customer writes, Control answers, the answer shows up in the list.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  static const _faq = [('faqCancelQ', 'faqCancelA'), ('faqPriceQ', 'faqPriceA'), ('faqProblemQ', 'faqProblemA'), ('faqSignInQ', 'faqSignInA')];

  final _text = TextEditingController();
  SupportCategory _category = SupportCategory.order;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShellScope.of(context).support.load();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _categoryLabel(Strings s, SupportCategory c) => switch (c) {
        SupportCategory.order => s['supportCatOrder'],
        SupportCategory.payment => s['supportCatPayment'],
        SupportCategory.app => s['supportCatApp'],
        SupportCategory.other => s['supportCatOther'],
      };

  Future<void> _openThread(SupportRequest r) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SupportThreadScreen(request: r)));
    // A reply in the thread reopens the request server-side; reload the mirrored status.
    if (mounted) ShellScope.of(context).support.load();
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    final result = await ShellScope.of(context).support.send(_category, _text.text);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _error = switch (result) {
        SupportSend.sent => null,
        SupportSend.tooShort => s['supportTooShort'],
        SupportSend.limit => s['supportLimit'],
        SupportSend.failed => s['supportFailed'],
      };
    });
    if (result == SupportSend.sent) {
      _text.clear();
      messenger.showSnackBar(SnackBar(content: Text(s['supportSent'])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final text = Theme.of(context).textTheme;
    final center = ShellScope.of(context).support;
    return Scaffold(
      appBar: AppBar(title: Text(s['support'])),
      body: ListenableBuilder(
        listenable: center,
        builder: (context, _) => ListView(
          key: const Key('support'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            Text(s['supportFaqTitle'], style: text.titleLarge),
            const SizedBox(height: ZSpace.sm),
            ZCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < _faq.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ExpansionTile(
                    key: Key('faq-${_faq[i].$1}'),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text(s[_faq[i].$1], style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    childrenPadding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(s[_faq[i].$2])],
                  ),
                ],
              ]),
            ),
            const SizedBox(height: ZSpace.md),
            Text(s['supportWrite'], style: text.titleLarge),
            const SizedBox(height: ZSpace.sm),
            Text(s['supportCategory'], style: text.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final c in SupportCategory.values)
                ChoiceChip(
                  key: Key('support-cat-${c.name}'),
                  label: Text(_categoryLabel(s, c)),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ]),
            const SizedBox(height: ZSpace.sm),
            TextField(
              key: const Key('support-message'),
              controller: _text,
              minLines: 3,
              maxLines: 6,
              maxLength: SupportCenter.maxLength,
              decoration: InputDecoration(labelText: s['supportMessage'], errorText: _error),
            ),
            const SizedBox(height: ZSpace.sm),
            FilledButton(key: const Key('support-send'), onPressed: _sending ? null : _send, child: Text(s['supportSend'])),
            const SizedBox(height: ZSpace.sm),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline, color: z.muted, size: 18),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(s['supportNoChat'], key: const Key('support-no-chat'), style: text.bodySmall?.copyWith(color: z.muted))),
            ]),
            const SizedBox(height: ZSpace.lg),
            if (center.items.isNotEmpty || center.loadFailed) Text(s['supportMine'], style: text.titleLarge),
            if (center.loadFailed)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(s['supportListFailed'], key: const Key('support-list-failed'))),
            for (final r in center.items)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: InkWell(
                  key: Key('support-request-${r.id}'),
                  onTap: () => _openThread(r),
                  borderRadius: BorderRadius.circular(12),
                  child: ZCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(_categoryLabel(s, r.category), style: text.titleMedium)),
                      Text(r.answered ? s['supportAnswered'] : s['supportOpen'], style: text.labelMedium?.copyWith(color: r.answered ? z.primary : z.muted)),
                    ]),
                    const SizedBox(height: 4),
                    Text(r.message),
                    Text('${formatDay(s.lang, r.createdAt)}, ${formatTime(r.createdAt)}', style: text.bodySmall?.copyWith(color: z.muted)),
                    if (r.reply != null) ...[
                      const Divider(height: ZSpace.lg),
                      Text(s['supportReply'], style: text.labelLarge),
                      Text(r.reply!, key: Key('support-reply-${r.id}')),
                    ],
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
