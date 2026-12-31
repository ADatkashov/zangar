import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../home/v31_widgets.dart';

import '../service_details/strings_details.dart' show groupedNumber, ratingLabel;
import '../ui/strings.dart';
import 'search_models.dart';

/// Master and company cards of the search results, with the helpers the service card shares.

String searchRating(Strings s, double? rating, int reviewCount) =>
    rating == null ? '' : '${ratingLabel(s.lang, rating)} (${groupedNumber(reviewCount)})';

Widget? searchImage(String? url, String? cacheKey) => url == null
    ? null
    : CachedNetworkImage(imageUrl: url, cacheKey: cacheKey, fit: BoxFit.cover, placeholder: (_, _) => const SizedBox.shrink(), errorWidget: (_, _, _) => const SizedBox.shrink());

class SearchMasterCard extends StatelessWidget {
  const SearchMasterCard({super.key, required this.master, required this.onTap});
  final CatalogMaster master;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        final initials = master.name.split(' ').take(2).map((p) => p.isEmpty ? '' : p.substring(0, 1)).join();
        return Semantics(
          container: true,
          button: true,
          onTap: onTap,
          label: [master.name, if (master.specialty != null) master.specialty!, if (master.partnerName != null) master.partnerName!].join(', '),
          excludeSemantics: true,
          child: V31ItemCard(
            thumb: V31Thumb(size: 56, round: true, image: searchImage(master.photoUrl, master.photoCacheKey), fallback: Text(initials, style: ZV31Text.subtitle.copyWith(color: z.onPrimarySoft))),
            title: master.name,
            meta: master.specialty,
            extra: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
              if (master.partnerName != null) Text(master.partnerName!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              if (master.rating != null) V31Rating(value: searchRating(s, master.rating, master.reviewCount)),
              if (master.experienceYears != null) Text(s['srExperience'].replaceAll('{n}', '${master.experienceYears}'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ]),
            trailing: master.verified ? Icon(Icons.verified_rounded, color: z.primary, size: 24, semanticLabel: s['rvVerified']) : null,
            onTap: onTap,
          ),
        );
      });
}

class SearchCompanyCard extends StatelessWidget {
  const SearchCompanyCard({super.key, required this.company});
  final CatalogCompany company;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        return Semantics(
          container: true,
          label: '${company.name}, ${s['srServiceCount'].replaceAll('{n}', '${company.serviceCount}')}',
          excludeSemantics: true,
          child: V31ItemCard(
            thumb: V31Thumb(image: searchImage(company.imageUrl, company.imageCacheKey)),
            title: company.name,
            meta: s['srServiceCount'].replaceAll('{n}', '${company.serviceCount}'),
            extra: company.rating == null ? null : V31Rating(value: searchRating(s, company.rating, company.reviewCount)),
          ),
        );
      });
}
