import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../../disputes/models.dart' show ControlApiException;
import '../access_denied_screen.dart';
import '../finance_v31_table.dart' show V31FilterPill;
import '../localization/loc.dart';

/// Operator text for a failed call of this section; the server code first, the correlation id appended.
String homeErrorText(Loc l, Object error) {
  if (error is! ControlApiException) return l['dirActionFailed'];
  final key = error.forbidden ? 'hm.err.forbidden' : 'hm.err.${error.code}';
  final text = l[key] == key ? l['dirActionFailed'] : l[key];
  final cid = error.correlationId;
  return cid == null || cid.isEmpty ? text : '$text ($cid)';
}

void homeSay(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Loading, forbidden or failed state of one tab while it has no data.
class HomePending extends StatelessWidget {
  const HomePending({super.key, required this.error, required this.onRetry, this.onHome, this.onSettings});
  final Object? error;
  final VoidCallback onRetry;
  final VoidCallback? onHome;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final e = error;
    if (e == null) {
      return ListView(
        key: const Key('home-loading'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 4; i++)
            const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 72)),
        ],
      );
    }
    if (e is ControlApiException && e.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: onHome, onSettings: onSettings);
    }
    return ZErrorState(
      key: const Key('home-error'),
      title: l['hmLoadFailed'],
      message: homeErrorText(l, e),
      retryLabel: l['retry'],
      onRetry: onRetry,
    );
  }
}

/// Coloured note inside a tab or a form.
class HomeNotice extends StatelessWidget {
  const HomeNotice(this.text, {super.key, this.icon = Icons.info_outline, this.warning = false});
  final String text;
  final IconData icon;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final tint = warning ? z.pending.fg : z.muted;
    return Container(
      padding: const EdgeInsets.all(ZSpace.sm),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: tint),
          const SizedBox(width: ZSpace.xs),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        ],
      ),
    );
  }
}

/// City dropdown; null is the «common / all cities» entry. A stored city that left the dictionary stays selectable
/// under its slug.
class HomeCityField extends StatelessWidget {
  const HomeCityField({
    super.key,
    required this.value,
    required this.cities,
    required this.nullLabel,
    required this.onChanged,
  });
  final String? value;
  final List<CityAdminRow> cities;
  final String nullLabel;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final slugs = [for (final c in cities) c.slug];
    return InputDecorator(
      decoration: InputDecoration(labelText: l['hmCity'], isDense: true),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          isDense: true,
          isExpanded: true,
          value: value,
          onChanged: onChanged,
          items: [
            DropdownMenuItem(value: null, child: Text(nullLabel)),
            for (final c in cities) DropdownMenuItem(value: c.slug, child: Text(c.name(l.lang), overflow: TextOverflow.ellipsis)),
            if (value != null && !slugs.contains(value)) DropdownMenuItem(value: value, child: Text(value!)),
          ],
        ),
      ),
    );
  }
}

/// What the city selector of the layout editor shows and changes; null [value] is the common layout.
class CityPick {
  const CityPick({required this.value, required this.cities, required this.onChanged});
  final String? value;
  final List<CityAdminRow> cities;
  final ValueChanged<String?>? onChanged;
}

/// The city selector as the V3.1 filter chip of the frame.
class CityPill extends StatelessWidget {
  const CityPill({super.key, required this.pick});
  final CityPick pick;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final value = pick.value;
    final label = value == null ? l['hmCommonLayout'] : cityName(pick.cities, value, l.lang);
    return PopupMenuButton<String>(
      key: const Key('home-city'),
      tooltip: l['hmCity'],
      enabled: pick.onChanged != null,
      initialValue: value ?? '',
      onSelected: (v) => pick.onChanged?.call(v.isEmpty ? null : v),
      itemBuilder: (_) => [
        PopupMenuItem(value: '', child: Text(l['hmCommonLayout'])),
        for (final c in pick.cities) PopupMenuItem(value: c.slug, child: Text(c.name(l.lang))),
        if (value != null && !pick.cities.any((c) => c.slug == value)) PopupMenuItem(value: value, child: Text(value)),
      ],
      child: V31FilterPill(label: label, active: true),
    );
  }
}

String cityName(List<CityAdminRow> cities, String slug, String lang) {
  for (final c in cities) {
    if (c.slug == slug) return c.name(lang);
  }
  return slug;
}
