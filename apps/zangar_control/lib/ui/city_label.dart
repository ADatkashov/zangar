/// The name of a city in [names] (slug to name). While the names are unknown the slug is shown capitalised.
String cityLabel(Map<String, String> names, String slug) => names[slug] ?? (slug.isEmpty ? '' : '${slug[0].toUpperCase()}${slug.substring(1)}');
