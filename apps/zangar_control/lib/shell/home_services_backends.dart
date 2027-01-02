import 'package:material_ui/material_ui.dart';
import '../account/account_security_api.dart';
import '../admin/access.dart';
import '../applications/applications_api.dart';
import '../catalog/catalog_api.dart';
import '../disputes/disputes_api.dart';
import '../home/home_api.dart';
import '../marketing/banners_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../reviews/reviews_api.dart';
import '../support/support_api.dart';
import 'app_settings.dart';

/// What the Home Services sections need from the console shell.
abstract interface class HomeServicesBackends {
  ControlAccess? get access;
  AccountSecurityApi? get accountSecurity;
  DisputesApi get api;
  ApplicationsApi? get applications;
  BannersApi? get banners;
  CatalogApi? get catalog;
  HomeManagementApi? get home;
  VoidCallback get onSignOut;
  ControlOrdersApi? get orders;
  PartnersApi get partners;
  ReviewsApi? get reviews;
  AppSettings get settings;
  SupportApi get support;
}
