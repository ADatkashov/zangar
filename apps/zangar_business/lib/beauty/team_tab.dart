import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_api.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'salon.dart';
import 'specialist_screen.dart';
import 'text_prompt.dart';

(String, String) specialistStatus(Specialist m) => !m.active
    ? ('deactivated', 'none')
    : m.invited
        ? ('invited', 'pending')
        : m.available
            ? ('available', 'succeeded')
            : ('unavailable', 'none');

class TeamTab extends StatefulWidget {
  const TeamTab({super.key, required this.api});
  final BeautyApi api;

  @override
  State<TeamTab> createState() => _TeamTabState();
}

class _TeamTabState extends State<TeamTab> {
  int _filter = 0;
  int _revision = 0;

  Future<void> _open(Specialist m) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SpecialistScreen(api: widget.api, id: m.id)));
    if (mounted) setState(() => _revision++);
  }

  Future<void> _add() async {
    final s = BeautyStrings.of(context);
    final name = await promptText(context, title: s['addMaster'], label: s['masterName'], action: s['add']);
    if (name == null || !mounted) return;
    Specialist? created;
    await beautyRun(context, () async => created = await widget.api.addSpecialist(name));
    if (created != null && mounted) await _open(created!);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['navTeam'],
      pills: BeautyPills(
        labels: [s['fAll'], s['fAvailable'], s['fInvited']],
        selected: _filter,
        onSelected: (i) => setState(() => _filter = i),
      ),
      bottom: FilledButton.icon(key: const Key('add-master'), onPressed: _add, icon: const Icon(Icons.add), label: Text(s['addMaster'])),
      body: BeautyLoad<List<Specialist>>(
        key: ValueKey(_revision),
        load: widget.api.specialists,
        builder: (context, all, _) {
          final team = all
              .where((m) => switch (_filter) { 1 => m.active && m.available, 2 => m.invited, _ => true })
              .toList();
          if (team.isEmpty) return BeautyList(children: [SizedBox(height: 300, child: ZEmptyState(title: s['noTeam']))]);
          return BeautyList(children: [
            BeautyRows(children: [
              for (final m in team)
                BeautyRow(
                  key: Key('specialist-${m.id}'),
                  initial: m.name.characters.first,
                  title: m.name,
                  subtitle: s[m.linked ? 'linked' : 'notLinked'],
                  trailing: BeautyChip(s[specialistStatus(m).$1], statusColors(context, specialistStatus(m).$2)),
                  onTap: () => _open(m),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}
