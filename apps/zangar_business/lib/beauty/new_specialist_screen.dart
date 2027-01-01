import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// Adds a specialist by name; returns the one the server created.
class NewSpecialistScreen extends StatefulWidget {
  const NewSpecialistScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  State<NewSpecialistScreen> createState() => _NewSpecialistScreenState();
}

class _NewSpecialistScreenState extends State<NewSpecialistScreen> {
  final _name = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    setState(() => _busy = true);
    Specialist? created;
    await beautyRun(context, () async => created = await widget.api.addSpecialist(_name.text.trim()));
    if (!mounted) return;
    if (created != null) {
      Navigator.of(context).pop(created);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['newMaster'],
      bottom: FilledButton(
        key: const Key('new-master-save'),
        onPressed: _busy || _name.text.trim().isEmpty ? null : _add,
        child: Text(s['add']),
      ),
      body: BeautyList(children: [
        SalonLabeled(
          s['masterName'],
          TextField(
            key: const Key('new-master-name'),
            controller: _name,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: s['masterNameHint'], counterText: ''),
            onChanged: (_) => setState(() {}),
          ),
        ),
      ]),
    );
  }
}
