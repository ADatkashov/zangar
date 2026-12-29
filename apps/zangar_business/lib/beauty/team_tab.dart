import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'media/beauty_media.dart';
import 'reviews_screen.dart';
import 'specialist_screen.dart';
import 'text_prompt.dart';

class TeamTab extends StatefulWidget {
  const TeamTab({super.key, required this.api, this.media = const BeautyMedia(), this.actions});
  final BeautyApi api;
  final BeautyMedia media;
  final List<Widget>? actions;

  @override
  State<TeamTab> createState() => _TeamTabState();
}

class _TeamTabState extends State<TeamTab> {
  int _filter = 0;
  int _revision = 0;

  Future<void> _open(Specialist m) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SpecialistScreen(api: widget.api, id: m.id, media: widget.media)));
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
      actions: widget.actions,
      pills: BeautyPills(
        labels: [s['fAll'], s['fAvailable'], s['fInvited']],
        selected: _filter,
        onSelected: (i) => setState(() => _filter = i),
      ),
      body: BeautyLoad<(List<Specialist>, ReviewSummaries)>(
        key: ValueKey(_revision),
        load: () async => (await widget.api.specialists(), await ReviewSummaries.load(widget.api)),
        builder: (context, data, _) {
          final (all, ratings) = data;
          final team = all
              .where((m) => switch (_filter) { 1 => m.active && m.available, 2 => m.invited, _ => true })
              .toList();
          final add = FilledButton.icon(
              key: const Key('add-master'), onPressed: _add, icon: const Icon(Icons.add), label: Text(s['addMaster']));
          if (team.isEmpty) return BeautyList(children: [add, SizedBox(height: 300, child: ZEmptyState(title: s['noTeam']))]);
          return BeautyList(children: [
            add,
            BeautyRows(children: [
              for (final m in team)
                BeautyRow(
                  key: Key('specialist-${m.id}'),
                  initial: m.name.characters.first,
                  imageUrl: m.photoUrl,
                  title: m.name,
                  subtitle: [s[m.linked ? 'linked' : 'notLinked'], ?ratings.label(m.id)].join(' · '),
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
