import 'package:material_ui/material_ui.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../booking/scope.dart';
import 'strings.dart';
import 'theme.dart';

String reasonLabel(Strings s, DisputeReason r) => switch (r) {
      DisputeReason.price => s['fbReasonPrice'],
      DisputeReason.quality => s['fbReasonQuality'],
      DisputeReason.noShow => s['fbReasonNoShow'],
      DisputeReason.damage => s['fbReasonDamage'],
      DisputeReason.other => s['fbReasonOther'],
    };

/// Report a problem with a completed order: one reason and a short description. The server allows one open report per order.
class DisputeScreen extends StatefulWidget {
  const DisputeScreen({super.key, required this.bookingId});
  final String bookingId;

  @override
  State<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends State<DisputeScreen> {
  DisputeReason _reason = DisputeReason.quality;
  final _description = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final api = BookingScope.of(context).api;
    if (_description.text.trim().isEmpty) {
      setState(() => _error = s['fbDescriptionRequired']);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await api.openDispute(widget.bookingId, reason: _reason, description: _description.text);
      if (mounted) nav.pop();
    } on BookingApiException catch (e) {
      if (!mounted) return;
      if (e.status == 409 && e.code == 'dispute_open') {
        nav.pop();
        return;
      }
      setState(() {
        _sending = false;
        _error = s['fbFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['fbFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final c = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: ListView(padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg), children: [
        Text(s['fbDisputeTitle'], style: t.headlineMedium),
        const SizedBox(height: ZSpace.md),
        Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
          for (final r in DisputeReason.values)
            ChoiceChip(key: Key('reason-${r.name}'), label: Text(reasonLabel(s, r)), selected: _reason == r, onSelected: _sending ? null : (_) => setState(() => _reason = r)),
        ]),
        const SizedBox(height: ZSpace.md),
        TextField(key: const Key('fb-description'), controller: _description, maxLength: 1000, maxLines: 5, decoration: InputDecoration(labelText: s['fbDescription'])),
        if (_error != null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(_error!, key: const Key('fb-error'), style: t.bodyMedium?.copyWith(color: c.danger, fontWeight: FontWeight.w600)),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: FilledButton(key: const Key('fb-dispute-submit'), onPressed: _sending ? null : _send, child: Text(s['fbDisputeSubmit']))),
      ),
    );
  }
}
