import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../service_details/strings_details.dart' show groupedNumber, ratingLabel;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import 'search_models.dart';

/// Master and company cards of the search results, with the helpers the service card shares.

String searchRating(Strings s, double? rating, int reviewCount) =>
    rating == null ? '' : '${ratingLabel(s.lang, rating)} (${groupedNumber(reviewCount)})';

Widget searchImage(String? url, String? cacheKey, double Function(double) u, ZHomeColors c) {
  final placeholder = ColoredBox(color: c.tile, child: Center(child: Icon(Icons.home_repair_service_rounded, color: c.icon, size: u(64))));
  return url == null
      ? placeholder
      : CachedNetworkImage(imageUrl: url, cacheKey: cacheKey, fit: BoxFit.cover, placeholder: (_, _) => placeholder, errorWidget: (_, _, _) => placeholder);
}

class SearchMasterCard extends StatelessWidget {
  const SearchMasterCard({super.key, required this.master, required this.onTap});
  final CatalogMaster master;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(36));
    final initials = master.name.split(' ').take(2).map((p) => p.isEmpty ? '' : p.substring(0, 1)).join();
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      label: [master.name, if (master.specialty != null) master.specialty!, if (master.partnerName != null) master.partnerName!].join(', '),
      excludeSemantics: true,
      child: GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: Container(
        padding: EdgeInsets.all(u(24)),
        decoration: BoxDecoration(color: c.card, borderRadius: radius, border: Border.all(color: c.cardBorder)),
        child: Row(children: [
          ClipOval(
            child: SizedBox(
              width: u(140),
              height: u(140),
              child: master.photoUrl == null
                  ? ColoredBox(color: c.tile, child: Center(child: Text(initials, style: zHomeText(size: u(52), weight: FontWeight.w800, color: c.accent))))
                  : searchImage(master.photoUrl, master.photoCacheKey, u, c),
            ),
          ),
          SizedBox(width: u(24)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(master.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink))),
                if (master.verified) ...[SizedBox(width: u(8)), Icon(Icons.verified_rounded, color: c.accent, size: u(40), semanticLabel: s['rvVerified'])],
              ]),
              if (master.specialty != null) Text(master.specialty!, style: zHomeText(size: u(28), color: c.hint)),
              if (master.partnerName != null) Text(master.partnerName!, style: zHomeText(size: u(26), color: c.hint)),
              SizedBox(height: u(8)),
              Wrap(spacing: u(16), runSpacing: u(4), children: [
                if (master.rating != null)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.star_rounded, color: refStar, size: u(34)),
                    SizedBox(width: u(6)),
                    Text(searchRating(s, master.rating, master.reviewCount), style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink)),
                  ]),
                if (master.experienceYears != null) Text(s['srExperience'].replaceAll('{n}', '${master.experienceYears}'), style: zHomeText(size: u(26), color: c.hint)),
              ]),
            ]),
          ),
        ]),
      ),
    ));
  }
}

class SearchCompanyCard extends StatelessWidget {
  const SearchCompanyCard({super.key, required this.company});
  final CatalogCompany company;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(36));
    return Semantics(
      container: true,
      label: '${company.name}, ${s['srServiceCount'].replaceAll('{n}', '${company.serviceCount}')}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.all(u(20)),
        decoration: BoxDecoration(color: c.card, borderRadius: radius, border: Border.all(color: c.cardBorder)),
        child: Row(children: [
          SizedBox(width: u(180), height: u(180), child: ClipRRect(borderRadius: BorderRadius.circular(u(28)), child: searchImage(company.imageUrl, company.imageCacheKey, u, c))),
          SizedBox(width: u(24)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(company.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.15)),
              SizedBox(height: u(6)),
              Text(s['srServiceCount'].replaceAll('{n}', '${company.serviceCount}'), style: zHomeText(size: u(28), color: c.hint)),
              SizedBox(height: u(8)),
              if (company.rating != null)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.star_rounded, color: refStar, size: u(34)),
                  SizedBox(width: u(6)),
                  Text(searchRating(s, company.rating, company.reviewCount), style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink)),
                ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
