import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zangar_device/zangar_device.dart';
import 'package:zangar_identity/zangar_identity.dart';

void main() {
  late InMemoryStore store;
  late String user;
  late List<XFile> lost;
  late int prompts;
  late bool? answer;
  final file = XFile('recovered.jpg');

  PhotoRecovery queue() => PhotoRecovery(
    store: store,
    owner: () => user,
    retrieve: () async {
      final files = lost;
      lost = [];
      return files;
    },
    confirm: (files) async {
      prompts++;
      return answer;
    },
  );

  setUp(() {
    store = InMemoryStore();
    user = 'first';
    prompts = 0;
    lost = [];
    answer = true;
  });

  Future<void> interrupt() async {
    final launched = Completer<void>();
    final abandoned = Completer<List<XFile>>();
    unawaited(queue().pick('order.1', 3, () {
      launched.complete();
      return abandoned.future;
    }));
    await launched.future;
    lost = [file];
  }

  test('a recreated picker asks before returning the batch, only once', () async {
    await interrupt();
    final next = queue();
    expect(await next.pick('order.1', 3, () async => []), [file]);
    expect(prompts, 1);
    lost = [file];
    expect(await next.pick('order.1', 3, () async => []), isEmpty);
    expect(prompts, 1);
  });

  test('another account or target cannot see the recovered preview', () async {
    await interrupt();
    user = 'second';
    expect(await queue().pick('order.1', 3, () async => []), isEmpty);
    await interrupt();
    expect(await queue().pick('order.2', 3, () async => []), isEmpty);
    expect(prompts, 0);
  });

  test('cancel does not open the camera or return the file', () async {
    await interrupt();
    answer = null;
    expect(await queue().pick('order.1', 3, () => fail('unexpected picker')), isEmpty);
    expect(prompts, 1);
  });

  test('choosing again replaces the abandoned selection', () async {
    await interrupt();
    answer = false;
    final fresh = XFile('new.jpg');
    expect(await queue().pick('order.1', 3, () async => [fresh]), [fresh]);
  });

  test('sign-out while the picker is open drops the result', () async {
    final active = queue();
    expect(await active.pick('order.1', 3, () async {
      active.invalidate();
      return [file];
    }), isEmpty);
  });
}
