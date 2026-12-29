import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../shell/ref_card.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'invite_card.dart';
import 'text_prompt.dart';
import 'time_off_screen.dart';

(String, String) specialistStatus(Specialist m) => !m.active
    ? ('deactivated', 'none')
    : m.invited
        ? ('invited', 'pending')
        : m.available
            ? ('available', 'succeeded')
            : ('unavailable', 'none');

/// One specialist: availability, account invite, time off, name and activation.
class SpecialistScreen extends StatefulWidget {
  const SpecialistScreen({super.key, required this.api, required this.id});
  final BeautyApi api;
  final String id;

  @override
  State<SpecialistScreen> createState() => _SpecialistScreenState();
}

class _SpecialistScreenState extends State<SpecialistScreen> {
  int _revision = 0;

  /// There is no read of one specialist: the list is the source.
  Future<Specialist> _load() async => (await widget.api.specialists())
      .firstWhere((m) => m.id == widget.id, orElse: () => throw const BeautyException('specialist_not_found'));

  Future<void> _run(Future<Object?> Function() action) async {
    await beautyRun(context, action);
    if (mounted) setState(() => _revision++);
  }

  Future<void> _rename(Specialist m) async {
    final s = BeautyStrings.of(context);
    final name = await promptText(context, title: s['rename'], label: s['masterName'], action: s['save'], initial: m.name);
    if (name != null) await _run(() => widget.api.updateSpecialist(m.id, name: name, active: m.active));
  }

  Future<void> _toggleActive(Specialist m) async {
    final s = BeautyStrings.of(context);
    if (m.active && !await beautyConfirm(context, title: s['deactivateAsk'], body: m.name, action: s['deactivate'])) return;
    await _run(() => widget.api.updateSpecialist(m.id, name: m.name, active: !m.active));
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['master'],
      body: BeautyLoad<Specialist>(
        key: ValueKey(_revision),
        load: _load,
        builder: (context, m, _) {
          final (status, colors) = specialistStatus(m);
          return BeautyList(children: [
            BeautyRows(children: [
              BeautyRow(
                initial: m.name.characters.first,
                title: m.name,
                subtitle: s[m.linked ? 'linked' : 'notLinked'],
                trailing: BeautyChip(s[status], statusColors(context, colors)),
              ),
            ]),
            BeautyRows(children: [
              BeautyRow(
                key: const Key('time-off'),
                icon: Icons.wb_sunny_outlined,
                title: s['timeOff'],
                subtitle: s['timeOffSub'],
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => TimeOffScreen(api: widget.api, specialist: m))),
              ),
              BeautyRow(key: const Key('rename'), icon: Icons.edit_outlined, title: s['rename'], onTap: () => _rename(m)),
            ]),
            if (m.active)
              RefCard(
                padding: EdgeInsets.zero,
                child: SwitchListTile(
                  key: const Key('available'),
                  title: Text(s['acceptsBookings']),
                  value: m.available,
                  onChanged: (v) => _run(() => widget.api.setAvailable(m.id, v)),
                ),
              ),
            if (m.active) InviteCard(api: widget.api, specialist: m, changed: () => setState(() => _revision++)),
            OutlinedButton(
              key: const Key('toggle-active'),
              onPressed: () => _toggleActive(m),
              child: Text(s[m.active ? 'deactivate' : 'activate']),
            ),
          ]);
        },
      ),
    );
  }
}
