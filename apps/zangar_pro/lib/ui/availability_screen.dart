import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'availability_hero.dart';
import 'pro_chrome.dart';
import 'pro_unsaved_guard.dart';
import 'schedule_summary.dart';
import 'strings.dart';

/// «Доступность» (ref 12): the switch is local until «Сохранить»; the server stays the authority.
class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({
    super.key,
    required this.api,
    required this.initialAvailable,
    this.management = false,
  });
  final JobsApi api;
  final bool initialAvailable;

  /// Ref 60 «Управление доступностью» (compact switch row); otherwise the ref 12 hero.
  final bool management;

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  late bool _on = widget.initialAvailable;

  /// What the server has; [_on] differs only while the specialist has an unsaved choice.
  late bool _saved = widget.initialAvailable;
  bool _busy = false;
  List<ProScheduleDay>? _days;

  @override
  void initState() {
    super.initState();
    widget.api
        .companySchedule()
        .then((d) {
          if (mounted) setState(() => _days = d);
        })
        .catchError((_) {});
  }

  /// Follows the server only while there is nothing unsaved.
  Future<void> _refresh() async {
    final me = await widget.api.me();
    if (!mounted || _busy || _on != _saved) return;
    setState(() => _on = _saved = me.available);
  }

  ValueChanged<bool>? get _toggle =>
      _busy ? null : (v) => setState(() => _on = v);

  Future<void> _save() async {
    if (_busy) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final me = await widget.api.setAvailability(_on);
      if (!mounted) return;
      nav.pop<ProMe>(me);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(s['saveFailed'])));
    }
  }

  /// Back asks before dropping an unsaved switch change; save/failed-save pops are programmatic and never blocked.
  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.availability},
    onRefresh: _refresh,
    child: ProUnsavedGuard(
      isDirty: () => _on != _saved && !_busy,
      child: Builder(builder: _page),
    ),
  );

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final narrow = MediaQuery.sizeOf(context).width < 340;
    final heading = TextStyle(
      fontFamily: 'Manrope',
      fontWeight: FontWeight.w800,
      color: z.ink,
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 58,
        automaticallyImplyLeading: false,
        title: const ProBrandRow(),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
        children: [
          Row(
            children: [
              Material(
                color: dark ? ProPalette.tileDark : const Color(0xFFEFE9E5),
                borderRadius: BorderRadius.circular(12),
                child: Semantics(
                  container: true,
                  button: true,
                  label: MaterialLocalizations.of(context).backButtonTooltip,
                  child: InkWell(
                    key: const Key('availability-back'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).maybePop(),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(Icons.chevron_left, size: 30, color: z.ink),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.25,
                  child: Semantics(
                    header: true,
                    child: Text(
                      s[widget.management ? 'availabilityManageTitle' : 'availabilityTitle'],
                      style: heading.copyWith(fontSize: widget.management ? 20 : (narrow ? 23 : 30), height: 1.2),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (widget.management) ...[
            const SizedBox(height: ZSpace.sm),
            Text(
              s['availabilityManageSubtitle'],
              style: TextStyle(fontSize: 14, height: 1.3, color: z.muted),
            ),
          ],
          const SizedBox(height: 18),
          if (widget.management)
            AvailabilityToggleRow(on: _on, onChanged: _toggle)
          else
            AvailabilityHero(on: _on, onChanged: _toggle),
          if (_days case final days? when days.isNotEmpty) ...[
            const SizedBox(height: 20),
            Semantics(
              header: true,
              child: Text(s['workDaysTitle'], style: heading.copyWith(fontSize: 18)),
            ),
            const SizedBox(height: 10),
            WorkDayChips(days: days),
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: Text(
                s['workIntervalsTitle'],
                style: heading.copyWith(fontSize: 18),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              s['workIntervalsHint'],
              style: TextStyle(fontSize: 14, color: z.muted),
            ),
            const SizedBox(height: 10),
            WorkIntervalsList(days: days),
          ],
          const SizedBox(height: 16),
          if (!widget.management) Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: z.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: z.outline),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 28, color: z.primary),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    s['availabilityInfo'],
                    style: TextStyle(
                      fontSize: 16.5,
                      height: 1.35,
                      color: z.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: widget.management ? 4 : 52),
          SizedBox(
            height: 62,
            child: FilledButton(
              key: const Key('availability-save'),
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: ProPalette.emerald,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              child: Text(_busy ? '…' : s[widget.management ? 'lineSaveChanges' : 'saveBtn']),
            ),
          ),
        ],
      ),
    );
  }
}
