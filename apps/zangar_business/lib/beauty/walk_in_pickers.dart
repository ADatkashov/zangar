import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// Adds or removes services of a new visit.
Future<void> showVisitServices(BuildContext context,
        {required List<SalonService> all, required List<String> chosen, required ValueChanged<String> toggle}) =>
    showSalonSheet<void>(context, builder: (context) {
      final s = BeautyStrings.of(context);
      return StatefulBuilder(
        builder: (context, setState) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
            SalonSheetTitle(s['services']),
            SalonChips(
              keys: [for (final x in all) Key('visit-service-${x.id}')],
              labels: [for (final x in all) '${x.title} · ${money(x.price)}'],
              selected: {for (final (i, x) in all.indexed) if (chosen.contains(x.id)) i},
              onSelected: (i) => setState(() => toggle(all[i].id)),
            ),
            FilledButton(
                key: const Key('visit-services-done'),
                onPressed: () => Navigator.pop(context),
                child: Text(s['apply'])),
          ]),
        ),
      );
    });

/// The specialist of a new visit; '' means any free one, null a closed sheet.
Future<String?> showVisitMasters(BuildContext context, {required List<Specialist> masters, required String? chosen}) =>
    showSalonSheet<String>(context, builder: (context) {
      final s = BeautyStrings.of(context);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SalonSheetTitle(s['master']),
          for (final (id, name) in [('', s['anyMaster']), for (final m in masters) (m.id, m.name)])
            ZV31ListRow(
              key: Key('visit-master-$id'),
              leading: SalonInitials(name),
              title: name,
              trailing: id == (chosen ?? '') ? '✓' : null,
              showChevron: false,
              onTap: () => Navigator.pop(context, id),
            ),
        ]),
      );
    });
