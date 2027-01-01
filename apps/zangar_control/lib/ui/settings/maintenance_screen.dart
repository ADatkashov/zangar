import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/access_scope.dart';
import '../../settings/platform_settings_api.dart';
import '../../shell/unsaved_guard.dart';
import '../localization/platform_settings_loc.dart';
import '../localization/settings_v31_loc.dart';
import '../localization/wire_strings.dart';
import '../wire_errors.dart';
import 'maintenance_parts.dart';
import 'settings_common.dart';
import 'v31_parts.dart';

/// Maintenance (slot 117): manual mode, one planned window, the read-only integrity check and the change journal.
/// Writes are offered only with `ADMINS_MANAGE`; the server enforces the same permission.
class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key, required this.api});
  final PlatformSettingsApi api;

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  final _message = TextEditingController();
  Map<String, dynamic>? _state, _integrity;
  Object? _error;
  bool _enabled = false, _busy = false;
  /// Which editor is open under its phone row.
  bool _modeOpen = false, _windowOpen = false;
  DateTime? _from, _to;
  String? _reason;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Map<String, dynamic>? get _window =>
      (_state?['window'] as Map?)?.cast<String, dynamic>();
  DateTime? _serverTime(String key) =>
      DateTime.tryParse('${_window?[key]}')?.toLocal();

  bool get _modeDirty =>
      _state != null &&
      (_enabled != (_state!['enabled'] == true) ||
          _message.text.trim() != ('${_state!['message'] ?? ''}'));
  bool get _windowDirty =>
      _state != null &&
      (_from != _serverTime('startsAt') ||
          _to != _serverTime('endsAt') ||
          _reason != _window?['reason']);

  void _resetMode() {
    _enabled = _state!['enabled'] == true;
    _message.text = '${_state!['message'] ?? ''}';
  }

  void _resetWindow() {
    _from = _serverTime('startsAt');
    _to = _serverTime('endsAt');
    _reason = _window?['reason'] as String?;
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final state = await widget.api.maintenance();
      if (!mounted) return;
      setState(() {
        _state = state;
        _resetMode();
        _resetWindow();
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on Object catch (e) {
      if (mounted) _say(wireErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Applies a saved state, refreshing only the draft of the part that was written so the other draft survives.
  void _applied(Map<String, dynamic> state, VoidCallback reset) {
    if (!mounted) return;
    setState(() {
      _state = state;
      reset();
    });
    _say(PsStrings.of(context)['saved']);
  }

  Future<void> _saveMode() async {
    final p = PsStrings.of(context);
    if (_enabled && _state!['enabled'] != true) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(p['confirmOn']),
          content: Text(p['confirmOnBody']),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(p['cancel']),
            ),
            FilledButton(
              key: const Key('mt-confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(p['confirm']),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await _run(
      () async => _applied(
        await widget.api.setMaintenanceMode(
          enabled: _enabled,
          message: _message.text,
        ),
        _resetMode,
      ),
    );
  }

  Future<void> _saveWindow() async {
    final from = _from, to = _to, reason = _reason;
    if (from == null ||
        to == null ||
        reason == null ||
        !to.isAfter(from) ||
        !to.isAfter(DateTime.now()) ||
        to.difference(from) > const Duration(hours: 24)) {
      _say(PsStrings.of(context)['windowInvalid']);
      return;
    }
    await _run(
      () async => _applied(
        await widget.api.scheduleWindow(
          startsAt: from,
          endsAt: to,
          reason: reason,
        ),
        _resetWindow,
      ),
    );
  }

  Future<DateTime?> _pick(DateTime? current) async {
    final now = DateTime.now();
    final base = current != null && current.isAfter(now) ? current : now;
    final day = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    return time == null
        ? null
        : DateTime(day.year, day.month, day.day, time.hour, time.minute);
  }

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final p = PsStrings.of(context);
    final own = SettingsV31Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final heading = ZV31Text.subtitle.copyWith(color: z.ink);
    final state = _state;
    if (state == null) {
      return SettingsPage(
        title: p['maintenanceTitle'],
        children: [SettingsPending(error: _error, onRetry: _load)],
      );
    }
    final manage = AccessScope.can(context, Perm.adminsManage);
    final on = state['inForce'] == true;
    final edit = manage && !_busy;
    Widget timeRow(String key, DateTime? value, ValueChanged<DateTime> set) =>
        Row(
          children: [
            Expanded(
              child: Text(
                '${p[key]}: ${value == null ? '—' : wireStamp(value)}',
              ),
            ),
            if (manage)
              IntrinsicWidth(
                child: TextButton(
                  key: Key('mt-pick-$key'),
                  onPressed: !edit
                      ? null
                      : () async {
                          final v = await _pick(value);
                          if (v != null && mounted) setState(() => set(v));
                        },
                  child: Text(p['pick']),
                ),
              ),
          ],
        );
    final phone = settingsPhone(context);
    final modePane = V31Pane(
            key: const Key('mt-mode'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  key: const Key('mt-switch'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(p['mode'], style: heading),
                  subtitle: Text(p['modeHint'], style: muted),
                  value: _enabled,
                  onChanged: edit ? (v) => setState(() => _enabled = v) : null,
                ),
                TextField(
                  key: const Key('mt-message'),
                  controller: _message,
                  enabled: edit,
                  maxLength: 300,
                  maxLines: 2,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: p['message']),
                ),
                if (manage)
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      key: const Key('mt-save-mode'),
                      onPressed: edit && _modeDirty ? _saveMode : null,
                      child: Text(p['save']),
                    ),
                  ),
              ],
            ),
          );
    final windowPane = V31Pane(
            key: const Key('mt-window'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(p['window'], style: heading),
                if (_window == null) ...[
                  V31Line(own['windowRow'], own['notSet']),
                  Text(p['noWindow'], style: muted),
                ],
                timeRow('starts', _from, (v) => _from = v),
                timeRow('ends', _to, (v) => _to = v),
                if (manage)
                  DropdownButtonFormField<String>(
                    key: ValueKey('mt-reason-$_reason'),
                    initialValue: _reason,
                    decoration: InputDecoration(labelText: p['reason']),
                    items: [
                      for (final r in const [
                        'planned_update',
                        'database',
                        'infrastructure',
                        'other',
                      ])
                        DropdownMenuItem(
                          value: r,
                          child: Text(p.wire('reason', r)),
                        ),
                    ],
                    onChanged: edit ? (v) => setState(() => _reason = v) : null,
                  )
                else if (_reason != null)
                  Text('${p['reason']}: ${p.wire('reason', _reason!)}'),
                if (manage) ...[
                  const SizedBox(height: ZSpace.sm),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: ZSpace.sm,
                    children: [
                      if (_window != null)
                        OutlinedButton(
                          key: const Key('mt-clear-window'),
                          onPressed: edit
                              ? () => _run(
                                  () async => _applied(
                                    await widget.api.clearWindow(),
                                    _resetWindow,
                                  ),
                                )
                              : null,
                          child: Text(p['clearWindow']),
                        ),
                      FilledButton(
                        key: const Key('mt-save-window'),
                        onPressed: edit && _windowDirty ? _saveWindow : null,
                        child: Text(p['save']),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
    IconData chevron(bool open) => open ? Icons.expand_less : Icons.expand_more;
    final from = _serverTime('startsAt'), to = _serverTime('endsAt');
    return UnsavedChangesGuard(
      isDirty: () => _modeDirty || _windowDirty,
      child: SettingsPage(
        title: p['maintenanceTitle'],
        isDirty: () => _modeDirty || _windowDirty,
        children: [
          // The phone frame is a summary of two rows (9615:422308); each opens its editor in place.
          if (phone) ...[
            SettingsCaption(
              '${p[on ? 'inForce' : 'working']}\n${p['updated']}: ${serverStamp(state['updatedAt'])}',
              key: const Key('mt-status'),
            ),
            SettingsRow(
              key: const Key('mt-row-mode'),
              title: p['mode'],
              value: own[state['enabled'] == true ? 'modeOn' : 'modeOff'],
              chevron: chevron(_modeOpen),
              onTap: () => setState(() => _modeOpen = !_modeOpen),
            ),
            if (_modeOpen) SettingsInset(child: modePane),
            SettingsRow(
              key: const Key('mt-row-window'),
              title: p['window'],
              lines: [if (from != null && to != null) '${wireStamp(from)} – ${wireStamp(to)}'],
              value: own[_window == null ? 'windowNone' : 'windowSet'],
              chevron: chevron(_windowOpen),
              onTap: () => setState(() => _windowOpen = !_windowOpen),
            ),
            if (_windowOpen) SettingsInset(child: windowPane),
          ] else
          V31Pane(
            key: const Key('mt-status'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZV31StatusTag(
                  p[on ? 'inForce' : 'working'],
                  tone: on ? ZV31Tone.warning : ZV31Tone.success,
                ),
                const SizedBox(height: ZSpace.xs),
                Text(
                  '${p['updated']}: ${serverStamp(state['updatedAt'])}',
                  style: muted,
                ),
              ],
            ),
          ),
          if (!manage)
            SettingsInset(child: Text(p['noManage'], key: const Key('mt-no-manage'), style: muted)),
          if (!phone) modePane,
          if (!phone) windowPane,
          SettingsInset(child: IntegrityCard(
            result: _integrity,
            onRun: _busy
                ? null
                : () => _run(() async {
                    final r = await widget.api.integrityCheck();
                    if (mounted) setState(() => _integrity = r);
                  }),
          )),
          SettingsInset(child: JournalCard(
            entries: (state['journal'] as List? ?? const [])
                .cast<Map<String, dynamic>>(),
          )),
        ],
      ),
    );
  }
}
