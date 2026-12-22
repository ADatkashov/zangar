import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/orders/strings_orders.dart';

void main() {
  final parameter = RegExp(r'\{\w+\}');
  List<String> parameters(String value) =>
      parameter.allMatches(value).map((match) => match[0]!).toList()..sort();

  for (final language in ['kk', 'en']) {
    test('order keys and interpolation parameters match in $language', () {
      final source = ordersStrings['ru']!;
      final target = ordersStrings[language]!;
      expect(target.keys, unorderedEquals(source.keys));
      for (final entry in source.entries) {
        final translation = target[entry.key]!;
        expect(translation.trim(), isNotEmpty, reason: entry.key);
        expect(
          parameters(translation),
          parameters(entry.value),
          reason: entry.key,
        );
      }
    });
  }
}
