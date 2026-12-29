import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'service_editor.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  int _revision = 0;

  Future<void> _edit(SalonService? service) async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute<bool>(builder: (_) => ServiceEditor(api: widget.api, service: service)));
    if ((saved ?? false) && mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    return BeautyPage(
      title: s['services'],
      bottom: FilledButton.icon(
        key: const Key('add-service'),
        onPressed: () => _edit(null),
        icon: const Icon(Icons.add),
        label: Text(s['addService']),
      ),
      body: BeautyLoad<List<SalonService>>(
        key: ValueKey(_revision),
        load: widget.api.services,
        builder: (context, services, _) {
          if (services.isEmpty) return BeautyList(children: [SizedBox(height: 360, child: ZEmptyState(title: s['noServices']))]);
          return BeautyList(children: [
            BeautyRows(children: [
              for (final service in services)
                BeautyRow(
                  key: Key('service-${service.id}'),
                  icon: Icons.content_cut,
                  title: service.title,
                  subtitle:
                      '${service.minutes} ${s['min']}${service.buffer > 0 ? ' · ${s['buffer']} ${service.buffer}' : ''}',
                  onTap: () => _edit(service),
                  trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(service.priceFrom ? '${s['from']} ${money(service.price)}' : money(service.price),
                        style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    service.suspended
                        ? BeautyChip(s['blocked'], statusColors(context, 'disputed'))
                        : BeautyChip(s[service.active ? 'active' : 'hidden'],
                            statusColors(context, service.active ? 'succeeded' : 'none')),
                  ]),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}
