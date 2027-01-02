/// The platform city list (slug, localized name) the console already has; Beauty stores only the slug.
typedef BeautyCities = Future<List<(String slug, String name)>> Function(String lang);

Future<Map<String, String>> cityNames(BeautyCities? cities, String lang) async {
  if (cities == null) return const {};
  try {
    return {for (final (slug, name) in await cities(lang)) slug: name};
  } on Exception {
    return const {}; // Names are a convenience: the slug is shown when the list cannot be read.
  }
}
