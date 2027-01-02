import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import 'control_gaps_loc.dart';
import 'geo_zones_loc.dart';
import 'home_loc.dart';
import 'home_mkt_v31_loc.dart';
import 'live_loc.dart';
import 'marketing_agents_loc.dart';
import 'marketing_audience_loc.dart';
import 'marketing_auto_loc.dart';
import 'marketing_center_loc.dart';
import 'marketing_content_loc.dart';
import 'marketing_edit_loc.dart';
import 'marketing_growth_loc.dart';
import 'marketing_ops_loc.dart';
import 'marketing_partner_loc.dart';
import 'marketing_setup_loc.dart';
import 'ops_loc.dart';
import 'pay_loc.dart';
import 'promo_loc.dart';
import 'service_editor_loc.dart';

const _own = <String, Map<String, String>>{
  'ru': {
    ...controlGapsRu,
    ...serviceEditorRu,
    ...geoZonesRu,
    ...marketingCenterRu,
    ...marketingOpsRu,
    ...marketingAutoRu,
    ...marketingPartnerRu,
    ...marketingGrowthRu,
    ...marketingAgentsRu,
    ...marketingAudienceRu,
    ...marketingContentRu,
    ...marketingEditRu,
    ...marketingSetupRu,
    ...promoRu,
    ...opsRu,
    ...payRu,
    ...homeRu,
    ...homeMktRu,
    ...liveRu,
  },
  'kk': {
    ...controlGapsKk,
    ...serviceEditorKk,
    ...geoZonesKk,
    ...marketingCenterKk,
    ...marketingOpsKk,
    ...marketingAutoKk,
    ...marketingPartnerKk,
    ...marketingGrowthKk,
    ...marketingAgentsKk,
    ...marketingAudienceKk,
    ...marketingContentKk,
    ...marketingEditKk,
    ...marketingSetupKk,
    ...promoKk,
    ...opsKk,
    ...payKk,
    ...homeKk,
    ...homeMktKk,
    ...liveKk,
  },
  'en': {
    ...controlGapsEn,
    ...serviceEditorEn,
    ...geoZonesEn,
    ...marketingCenterEn,
    ...marketingOpsEn,
    ...marketingAutoEn,
    ...marketingPartnerEn,
    ...marketingGrowthEn,
    ...marketingAgentsEn,
    ...marketingAudienceEn,
    ...marketingContentEn,
    ...marketingEditEn,
    ...marketingSetupEn,
    ...promoEn,
    ...opsEn,
    ...payEn,
    ...homeEn,
    ...homeMktEn,
    ...liveEn,
  },
};

/// Lookup for the screens wired to the catalog editor, geography and marketing center APIs. Keys of those screens live in
/// their own `localization/*_loc.dart` files; everything else falls through to the shared [Strings] (ru as last resort).
class Loc {
  Loc(this.base);

  factory Loc.of(BuildContext context) => Loc(Strings.of(context));

  final Strings base;

  String get lang => base.lang;

  String operator [](String key) => _own[lang]?[key] ?? _own['ru']![key] ?? base[key];
}
