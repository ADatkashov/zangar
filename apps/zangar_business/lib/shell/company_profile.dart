import '../onboarding/onboarding_api.dart';

/// Company data for the hub: the editable partner profile (`GET /partner/profile`),
/// falling back to the onboarding application view on older servers.
class CompanyProfile {
  const CompanyProfile({
    this.tradeName,
    this.legalName,
    this.city,
    this.sector,
    this.description,
    this.address,
    this.phone,
    this.whatsapp,
    this.status = '',
    this.citySlug,
    this.registration,
    this.hasLogo,
  });

  final String? tradeName;
  final String? legalName;

  /// Display label: the setup name for the stored city slug when it resolves, otherwise the stored value.
  final String? city;
  final String? sector;
  final String? description;
  final String? address;
  final String? phone;
  final String? whatsapp;

  /// Server status enum (`ACTIVE`, `DRAFT`, ...), shown as returned.
  final String status;

  /// The stored city slug behind [city], for prefilling the edit form's city picker.
  final String? citySlug;

  /// Registration number of the approved application and the key of its label; read-only, never sent back.
  final ({String labelKey, String number})? registration;

  /// Whether the server holds a logo; null when it offers no logo upload (older server).
  final bool? hasLogo;

  static ({String labelKey, String number})? _registrationOf(Object? company) {
    if (company is! Map) return null;
    final number = _text(company['registrationNumber']);
    if (number == null) return null;
    return (labelKey: company['legalForm'] == 'SOLE_TRADER' ? 'companyIin' : 'companyBin', number: number);
  }

  CompanyProfile _withRegistration(Object? company) => CompanyProfile(
    tradeName: tradeName,
    legalName: legalName,
    city: city,
    sector: sector,
    description: description,
    address: address,
    phone: phone,
    whatsapp: whatsapp,
    status: status,
    citySlug: citySlug,
    registration: _registrationOf(company),
    hasLogo: hasLogo,
  );

  static String? _text(Object? value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  /// Parses one `BusinessApplication` payload. [resolveOption] maps a stored
  /// slug (city/sector) to its setup label for [lang]; unresolved slugs stay as-is.
  factory CompanyProfile.fromApplication(
    OnboardingData data, {
    String lang = 'ru',
    String? Function(String slug)? resolveCity,
    String? Function(String slug)? resolveSector,
  }) {
    final profile = data['profile'] as Map?;
    final company = data['company'] as Map?;
    final citySlug = _text(profile?['city']);
    final sectorSlug = _text(company?['sector']);
    return CompanyProfile(
      tradeName: _text(profile?['tradeName']),
      legalName: _text(company?['officialName']),
      city: citySlug == null ? null : (resolveCity?.call(citySlug) ?? citySlug),
      sector: sectorSlug == null
          ? null
          : (resolveSector?.call(sectorSlug) ?? sectorSlug),
      description: _text(profile?['description']),
      address: _text(profile?['address']),
      phone: _text(profile?['phone']),
      whatsapp: _text(profile?['whatsapp']),
      status: _text(data['status']) ?? '',
      citySlug: citySlug,
      registration: _registrationOf(company),
    );
  }

  /// Parses one flat `PartnerProfile` payload; slugs resolve through setup the same way.
  factory CompanyProfile.fromPartnerProfile(
    OnboardingData data, {
    String lang = 'ru',
    String? Function(String slug)? resolveCity,
    String? Function(String slug)? resolveSector,
  }) {
    final citySlug = _text(data['city']);
    final sectorSlug = _text(data['sector']);
    return CompanyProfile(
      tradeName: _text(data['tradeName']),
      legalName: _text(data['legalName']),
      city: citySlug == null ? null : (resolveCity?.call(citySlug) ?? citySlug),
      sector: sectorSlug == null ? null : (resolveSector?.call(sectorSlug) ?? sectorSlug),
      description: _text(data['description']),
      address: _text(data['address']),
      phone: _text(data['phone']),
      whatsapp: _text(data['whatsapp']),
      status: _text(data['status']) ?? '',
      citySlug: citySlug,
      hasLogo: data['hasLogo'] as bool?,
    );
  }

  bool get isEmpty =>
      tradeName == null &&
      legalName == null &&
      city == null &&
      address == null &&
      phone == null &&
      description == null &&
      sector == null &&
      status.isEmpty;
}

String? _optionName(
  OnboardingData setup,
  String section,
  String slug,
  String lang,
) {
  for (final item in (setup[section] as List?) ?? const []) {
    final option = item as Map?;
    if (option?['slug']?.toString() == slug) {
      final key = switch (lang) {
        'kk' => 'nameKk',
        'en' => 'nameEn',
        _ => 'nameRu',
      };
      final name = option?[key]?.toString().trim();
      return name == null || name.isEmpty ? null : name;
    }
  }
  return null;
}

/// Loads the company profile, preferring the partner profile endpoint and falling
/// back to the onboarding application on older servers. City/sector slugs resolve
/// best-effort through `GET /business-onboarding/setup`; failure keeps stored values.
Future<CompanyProfile> loadCompanyProfile(
  OnboardingApi api,
  String lang,
) async {
  String? Function(String)? resolveCity;
  String? Function(String)? resolveSector;
  try {
    final setup = await api.setup();
    resolveCity = (slug) => _optionName(setup, 'cities', slug, lang);
    resolveSector = (slug) => _optionName(setup, 'sectors', slug, lang);
  } catch (_) {
    // the labels stay unresolved; the stored slugs are still shown
  }
  try {
    final partner = await api.partnerProfile();
    if (partner['profile'] is! Map) {
      final profile = CompanyProfile.fromPartnerProfile(
        partner,
        lang: lang,
        resolveCity: resolveCity,
        resolveSector: resolveSector,
      );
      try {
        return profile._withRegistration((await api.load())['company']);
      } catch (_) {
        return profile; // not the representative's account: no registration row
      }
    }
  } catch (_) {
    // older server without the partner profile endpoint: the application view below is the source
  }
  final data = await api.load();
  return CompanyProfile.fromApplication(
    data,
    lang: lang,
    resolveCity: resolveCity,
    resolveSector: resolveSector,
  );
}
