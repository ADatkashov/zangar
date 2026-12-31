import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_v31.dart';
import 'strings.dart';

/// «Тип услуги»: a segmented control (home / office / both) mapped to the
/// contract's `serviceType`.
class ServiceTypeRow extends StatelessWidget {
  const ServiceTypeRow({super.key, required this.type, required this.onChanged});
  final ServiceType type;
  final ValueChanged<ServiceType> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final labels = {ServiceType.home: s['svcTypeHome'], ServiceType.office: s['svcTypeOffice'], ServiceType.both: s['svcTypeBoth']};
    final pills = DecoratedBox(
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          children: [
            for (final t in ServiceType.values)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: t == type,
                  child: InkWell(
                    key: Key('svc-type-${t.name}'),
                    borderRadius: BorderRadius.circular(z.radiusChip),
                    onTap: () => onChanged(t),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      decoration: BoxDecoration(
                        color: t == type ? z.surface : null,
                        borderRadius: BorderRadius.circular(z.radiusChip),
                        border: Border.all(color: t == type ? z.controlBorder : Colors.transparent),
                      ),
                      child: Text(
                        labels[t]!,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: ZV31Text.captionStrong.copyWith(color: t == type ? z.ink : z.inkMuted),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return ServiceField(label: s['svcType'], child: pills);
  }
}
