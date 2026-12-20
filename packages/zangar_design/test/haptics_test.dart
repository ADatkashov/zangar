import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];
  var fail = false;

  setUp(() {
    calls.clear();
    fail = false;
    ZHaptics.resetForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        if (fail) throw PlatformException(code: 'unavailable');
        calls.add(call.arguments as String);
      }
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

  test('selection, success and error map to distinct system haptics', () async {
    ZHaptics.selection();
    expect(calls, ['HapticFeedbackType.selectionClick']);
    ZHaptics.resetForTest();
    ZHaptics.success();
    ZHaptics.resetForTest();
    ZHaptics.error();
    expect(calls, ['HapticFeedbackType.selectionClick', 'HapticFeedbackType.mediumImpact', 'HapticFeedbackType.heavyImpact']);
  });

  test('a second haptic inside the minimum gap is dropped', () {
    ZHaptics.selection();
    ZHaptics.selection();
    ZHaptics.error();
    expect(calls, hasLength(1));
  });

  test('a platform failure never throws to the caller', () async {
    fail = true;
    expect(ZHaptics.error, returnsNormally);
    await Future<void>.delayed(Duration.zero);
  });
}
