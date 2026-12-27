import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_pro/config.dart';

void main() {
  test('the version the app shows is the one in pubspec.yaml', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(AppConfig.version, line.split(' ').last.split('+').first);
  });

  test('no other version source is compiled in', () {
    final sources = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    expect([for (final f in sources) if (f.readAsStringSync().contains('APP_VERSION')) f.path], isEmpty);
  });
}
