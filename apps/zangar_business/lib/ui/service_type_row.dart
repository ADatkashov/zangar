import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'strings.dart';

/// «Тип услуги» (refs 35/42): a lavender pill group (home / office / both) mapped to the
/// contract's `serviceType`.
class ServiceTypeRow extends StatelessWidget {
  const ServiceTypeRow({super.key, required this.type, required this.onChanged});
  final ServiceType type;
  final ValueChanged<ServiceType> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final labels = {ServiceType.home: s['svcTypeHome'], ServiceType.office: s['svcTypeOffice'], ServiceType.both: s['svcTypeBoth']};
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.work_outline, color: z.primary),
        const SizedBox(width: ZSpace.sm),
        Flexible(child: Text(s['svcType'], style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
      ],
    );
    final pills = DecoratedBox(
      decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(24)),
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
                    borderRadius: BorderRadius.circular(21),
                    onTap: () => onChanged(t),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                      decoration: BoxDecoration(color: t == type ? z.primary : Colors.transparent, borderRadius: BorderRadius.circular(21)),
                      child: Text(
                        labels[t]!,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w600, color: t == type ? Colors.white : z.ink),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    // Ref 35: label and pills on one line when there is room, stacked on narrow screens / large text.
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 330 && MediaQuery.textScalerOf(context).scale(14) <= 16;
        return wide
            ? Row(children: [Expanded(flex: 2, child: label), const SizedBox(width: ZSpace.sm), Expanded(flex: 3, child: pills)])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [label, const SizedBox(height: ZSpace.sm), pills]);
      },
    );
  }
}
