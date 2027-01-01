import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_unsaved_guard.dart';
import 'schedule_widgets.dart';
import 'strings.dart';

/// Opens the V3.1 «Доступность» sheet; resolves to the saved profile, null when nothing was saved.
/// No drag to dismiss: a drag would skip the unsaved-change question.
Future<ProMe?> openAvailability(BuildContext context, {required JobsApi api, required bool available}) =>
    showModalBottomSheet<ProMe>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => AvailabilityScreen(api: api, initialAvailable: available),
    );

/// The content of the availability sheet: the switch is local until «Сохранить»; the server stays
/// the authority.
class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({super.key, required this.api, required this.initialAvailable});
  final JobsApi api;
  final bool initialAvailable;

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  late bool _on = widget.initialAvailable;

  /// What the server has; [_on] differs only while the specialist has an unsaved choice.
  late bool _saved = widget.initialAvailable;
  bool _busy = false;

  /// The last save failed: said in the sheet, where a snack bar would be hidden behind it.
  bool _failed = false;

  /// Follows the server only while there is nothing unsaved.
  Future<void> _refresh() async {
    final me = await widget.api.me();
    if (!mounted || _busy || _on != _saved) return;
    setState(() => _on = _saved = me.available);
  }

  Future<void> _save() async {
    if (_busy) return;
    final nav = Navigator.of(context);
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final me = await widget.api.setAvailability(_on);
      if (!mounted) return;
      nav.pop<ProMe>(me);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  /// Back asks before dropping an unsaved switch change; save/failed-save pops are programmatic and never blocked.
  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.availability},
    onRefresh: _refresh,
    child: ProUnsavedGuard(
      isDirty: () => _on != _saved && !_busy,
      child: ScheduleTheme(child: Builder(builder: _sheet)),
    ),
  );

  Widget _sheet(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Material(
      color: z.surface,
      borderRadius: BorderRadius.vertical(top: Radius.circular(z.radiusSheet)),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + MediaQuery.viewPaddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, s, z),
            const SizedBox(height: 12),
            MergeSemantics(
              child: Row(
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(s['availabilityManageOn'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Semantics(
                    label: s['availableForOrders'],
                    child: Switch(
                      key: const Key('availability-screen-switch'),
                      value: _on,
                      onChanged: _busy ? null : (v) => setState(() => _on = v),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ScheduleNotice(icon: Icons.info_outline, text: s['availabilityKeepsAccepted']),
            if (_failed) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(s['saveFailed'], style: ZV31Text.body.copyWith(color: z.dangerFg)),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('availability-save'),
              onPressed: _busy ? null : _save,
              child: Text(_busy ? '…' : s['saveBtn']),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, Strings s, ZV31 z) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(s['availabilityTitle'], style: ZV31Text.title.copyWith(color: z.ink)),
            ),
            const SizedBox(height: 4),
            Text(s['availabilityEffect'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ],
        ),
      ),
      const SizedBox(width: 12),
      IconButton(
        key: const Key('availability-back'),
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        onPressed: () => Navigator.of(context).maybePop(),
        style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, fixedSize: const Size(48, 48)),
        icon: Semantics(
          label: MaterialLocalizations.of(context).closeButtonTooltip,
          child: ZV31Icon(ZV31Glyph.close, size: 20, color: z.ink),
        ),
      ),
    ],
  );
}
