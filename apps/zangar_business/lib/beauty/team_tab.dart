import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'media/beauty_media.dart';
import 'new_specialist_screen.dart';
import 'specialist_screen.dart';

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
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => SpecialistScreen(api: widget.api, id: m.id, media: widget.media)));
    if (mounted) setState(() => _revision++);
  }

  Future<void> _add() async {
    final created = await Navigator.of(context)
        .push(MaterialPageRoute<Specialist>(builder: (_) => NewSpecialistScreen(api: widget.api)));
    if (created != null && mounted) await _open(created);
  }

  /// «Принимает записи · аккаунт подключён», as on BZ-V3-159.
  static String _status(BeautyStrings s, Specialist m) => !m.active
      ? s['deactivated']
      : m.invited
          ? s['awaitingInvite']
          : '${s[m.available ? 'acceptsBookings' : 'unavailable']} · ${s[m.linked ? 'linked' : 'notLinked'].toLowerCase()}';

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['navTeam'],
      actions: widget.actions,
      body: BeautyLoad<List<Specialist>>(
        key: ValueKey(_revision),
        load: widget.api.specialists,
        builder: (context, all, _) {
          final team = all
              .where((m) => switch (_filter) { 1 => m.active && m.available, 2 => m.invited, _ => true })
              .toList();
          return BeautyList(children: [
            SalonChips(
              labels: [s['fAll'], s['fAvailable'], s['fInvited']],
              selected: {_filter},
              onSelected: (i) => setState(() => _filter = i),
            ),
            if (team.isEmpty)
              SizedBox(height: 240, child: ZEmptyState(title: s['noTeam']))
            else
              SalonDivided([
                for (final m in team)
                  ZV31ListRow(
                    key: Key('specialist-${m.id}'),
                    leading: SalonPerson(m.name, photoUrl: m.photoUrl),
                    title: m.name,
                    subtitle: _status(s, m),
                    onTap: () => _open(m),
                  ),
              ]),
            FilledButton.icon(
                key: const Key('add-master'),
                onPressed: _add,
                icon: const ZV31Icon(ZV31Glyph.plus, size: 20),
                label: Text(s['addMaster'])),
          ]);
        },
      ),
    );
  }
}
