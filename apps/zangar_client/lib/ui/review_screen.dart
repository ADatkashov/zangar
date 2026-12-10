import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import 'components.dart';
import 'status_screen.dart';
import 'strings.dart';
import 'strings_booking.dart';
import 'theme.dart';

/// Review before sending. Sending is one explicit tap; the request is never auto-retried (no duplicate bookings).
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.draft});
  final BookingDraft draft;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  bool _sending = false;
  String? _error;

  Future<void> _send() async {
    if (_sending) return; // single-flight
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final api = BookingScope.of(context).api;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final r = await api.submit(widget.draft);
      if (!mounted) return;
      nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => StatusScreen(request: r, justSent: true)));
    } on SlotTaken {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['slotTaken'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['sendFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final d = widget.draft;
    void back() => Navigator.of(context).pop();
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg),
        children: [
          Text(s['reviewTitle'], style: t.headlineMedium),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(children: [
              SummaryRow(label: s['rowService'], value: d.service.title),
              const Divider(height: 1),
              SummaryRow(label: s['rowMaster'], value: d.service.masterName),
              const Divider(height: 1),
              SummaryRow(label: s['rowDate'], value: formatDay(s.lang, d.slot), onChange: back, changeLabel: s['change']),
              const Divider(height: 1),
              SummaryRow(label: s['rowTime'], value: formatTime(d.slot), onChange: back, changeLabel: s['change']),
              const Divider(height: 1),
              SummaryRow(label: s['rowAddress'], value: d.address, onChange: back, changeLabel: s['change']),
              if (d.comment.trim().isNotEmpty) ...[
                const Divider(height: 1),
                SummaryRow(label: s['rowComment'], value: d.comment.trim()),
              ],
            ]),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['needsConfirm'], style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
          const SizedBox(height: ZSpace.sm),
          Text(
            switch (d.service.priceType) {
              'fixed' => formatPrice(d.service.priceFromTenge),
              'negotiable' => s['detailsPriceNegotiable'],
              'after_diagnostics' => s['detailsPriceDiagnostics'],
              _ => '${s['priceFrom']} ${formatPrice(d.service.priceFromTenge)}',
            },
            style: t.titleLarge?.copyWith(color: ZangarColors.of(context).primary)),
          if (_error != null) ...[
            const SizedBox(height: ZSpace.md),
            Text(_error!, key: const Key('send-error'), style: TextStyle(color: ZangarColors.of(context).danger, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FilledButton(key: const Key('send'), onPressed: _sending ? null : _send, child: Text(_sending ? s['sending'] : s['sendRequest'])),
            TextButton(key: const Key('review-back'), onPressed: _sending ? null : back, child: Text(s['back2'])),
          ]),
        ),
      ),
    );
  }
}
