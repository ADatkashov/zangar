import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../home/home_models.dart';
import '../../home/home_offers.dart';
import '../localization/loc.dart';
import '../marketing/marketing_format.dart' show tenge;
import 'home_list_tab.dart';
import 'home_parts.dart';
import 'publication_window.dart';

Widget _card(BuildContext context, {required Key key, required VoidCallback? onOpen, required String title,
    required List<String> lines, required ZStatusKind kind, required String status}) {
  final t = Theme.of(context).textTheme;
  return ZCard(
    key: key,
    onTap: onOpen,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: t.titleSmall),
        for (final line in lines) Text(line, style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
        const SizedBox(height: ZSpace.xs),
        Align(alignment: Alignment.centerRight, child: ZStatusBadge(kind: kind, label: status)),
      ],
    ),
  );
}

Widget collectionCard(BuildContext context, HomeCollection c, HomeDirectory directory, VoidCallback? onOpen) {
  final l = Loc.of(context);
  return _card(
    context,
    key: Key('home-collection-${c.id}'),
    onOpen: onOpen,
    title: c.title(l.lang) ?? l['hmUntitled'],
    lines: [
      [
        l['hm.sec.${c.section}'],
        c.city == null ? l['hmAllCities'] : cityName(directory.cities, c.city!, l.lang),
      ].join(' · '),
      l['hmServicesCount'].replaceAll('{n}', '${c.services.length}'),
      cityPeriod(l, c.startsAt, c.endsAt),
    ],
    kind: c.active ? ZStatusKind.success : ZStatusKind.neutral,
    status: l[c.active ? 'hmActive' : 'hmInactive'],
  );
}

Widget offerCard(BuildContext context, HomeOffer o, HomeDirectory directory, VoidCallback? onOpen) {
  final l = Loc.of(context);
  return _card(
    context,
    key: Key('home-offer-${o.id}'),
    onOpen: onOpen,
    title: '−${o.input.percent}% · ${o.serviceTitle}',
    lines: [
      cityName(directory.cities, o.city, l.lang),
      '${tenge(o.basePrice)} → ${tenge(o.discountedPrice)}',
      cityPeriod(l, o.input.startsAt, o.input.endsAt),
      o.input.partnerAgreement,
    ],
    kind: o.live ? ZStatusKind.success : ZStatusKind.neutral,
    status: l[!o.input.active ? 'hmInactive' : o.live ? 'hmLive' : 'hmNotLive'],
  );
}
