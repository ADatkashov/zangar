import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';

import 'order_fixtures.dart';

void main() {
  testWidgets('a long name is not cut: status moves under it, a short name keeps it on the right', (t) async {
    const short = Specialist(id: 'a', name: 'Аян Ли', linked: true, active: true);
    const long = Specialist(id: 'b', name: 'Линк Специалистовский', linked: true, active: true);
    await pump(t, FakeApi([], team: [short, long]), size: const Size(412, 915));
    await t.tap(find.byKey(const Key('tab-team')));
    await t.pumpAndSettle();
    bool below(String id) =>
        t.getTopLeft(find.byKey(Key('specialist-link-$id'))).dy > t.getBottomLeft(find.byKey(Key('specialist-name-$id'))).dy;
    expect(below('a'), isFalse);
    expect(below('b'), isTrue);
    final name = t.renderObject<RenderParagraph>(find.byKey(const Key('specialist-name-b')));
    expect(name.didExceedMaxLines, isFalse);
  });
}
