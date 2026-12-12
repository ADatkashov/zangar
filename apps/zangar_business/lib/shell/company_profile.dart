import '../onboarding/onboarding_api.dart';

/// Read-only company data from `GET /business-onboarding` (`BusinessApplication`).
/// Editing an approved company has no contract yet, so nothing here is editable.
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

/// Loads the application and best-effort resolves city/sector slugs through
/// `GET /business-onboarding/setup`; a setup failure keeps the stored values.
Future<CompanyProfile> loadCompanyProfile(
  OnboardingApi api,
  String lang,
) async {
  final data = await api.load();
  String? Function(String)? resolveCity;
  String? Function(String)? resolveSector;
  try {
    final setup = await api.setup();
    resolveCity = (slug) => _optionName(setup, 'cities', slug, lang);
    resolveSector = (slug) => _optionName(setup, 'sectors', slug, lang);
  } catch (_) {
    // the labels stay unresolved; the stored slugs are still shown
  }
  return CompanyProfile.fromApplication(
    data,
    lang: lang,
    resolveCity: resolveCity,
    resolveSector: resolveSector,
  );
}
