import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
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
  });
  final JobsApi api;
  final bool initialAvailable;

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  late bool _on = widget.initialAvailable;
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
  Widget build(BuildContext context) => ProUnsavedGuard(
    isDirty: () => _on != widget.initialAvailable && !_busy,
    child: Builder(builder: _page),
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
                      s['availabilityTitle'],
                      style: heading.copyWith(fontSize: narrow ? 23 : 30, height: 1.2),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.fromLTRB(22, 22, 16, 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? const [Color(0xFF173A30), Color(0xFF122A24)]
                    : const [Color(0xFFE3F6EB), Color(0xFFCDEEDC)],
              ),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          _on ? s['availableForOrders'] : s['unavailCardTitle'],
                          style: heading.copyWith(fontSize: narrow ? 23 : 30, height: 1.2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 76,
                        height: 46,
                        child: Center(
                          child: Transform.scale(
                            scale: 1.4,
                            child: Semantics(
                              container: true,
                              label: s['availableForOrders'],
                              child: Switch(
                              key: const Key('availability-screen-switch'),
                              value: _on,
                              onChanged: _busy
                                  ? null
                                  : (v) => setState(() => _on = v),
                              thumbColor: const WidgetStatePropertyAll(
                                Colors.white,
                              ),
                              trackColor: WidgetStatePropertyAll(
                                _on ? const Color(0xFF047857) : Colors.black26,
                              ),
                              trackOutlineColor: const WidgetStatePropertyAll(
                                Colors.transparent,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          _on ? s['availabilityOnBody'] : s['unavailCardBody'],
                          style: TextStyle(
                            fontSize: 19,
                            height: 1.35,
                            color: z.muted,
                          ),
                        ),
                      ),
                      // the picture needs room: on narrow cards the text keeps the full width
                      if (MediaQuery.sizeOf(context).width >= 340) ...[
                        const SizedBox(width: 8),
                        ProCalendarIllustration(available: _on, size: 170),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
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
          Container(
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
          const SizedBox(height: 52),
          SizedBox(
            height: 62,
            child: FilledButton(
              key: const Key('availability-save'),
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF047857),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              child: Text(_busy ? '…' : s['saveBtn']),
            ),
          ),
        ],
      ),
    );
  }
}
