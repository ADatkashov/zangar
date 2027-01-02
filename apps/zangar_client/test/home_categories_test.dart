import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/shell/quick_category_chips.dart';
import 'package:zangar_design/zangar_design.dart';

const _categories = [
  HomeCategory(id: 'c1', title: 'Климат (кондиционеры)', icon: 'climate'),
  HomeCategory(id: 'c2', title: 'Сантехника', icon: 'plumbing'),
];

Widget _app(double width, double scale) => MaterialApp(
      theme: zangarV31Theme(ZV31Family.client, Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Center(child: SizedBox(width: width, child: QuickCategoryChips(categories: _categories, onOpen: (_) {}, allLabel: 'Все', onAll: () {}))),
        ),
      ),
    );

void main() {
  test('a circle drops a trailing explanation, never a whole name', () {
    expect(categoryShortName('Климат (кондиционеры)'), 'Климат');
    expect(categoryShortName('Бытовая техника'), 'Бытовая техника');
    expect(categoryShortName('(другое)'), '(другое)');
  });

  testWidgets('one row when the words fit, fewer when a word would break', (t) async {
    await t.pumpWidget(_app(700, 1));
    double left(String k) => t.getTopLeft(find.byKey(Key(k))).dy;
    expect(left('category-tile-c1'), left('all-categories'));
    expect(find.bySemanticsLabel(RegExp('кондиционеры')), findsOneWidget);
    await t.pumpWidget(_app(240, 2));
    await t.pumpAndSettle();
    expect(left('all-categories'), greaterThan(left('category-tile-c1')));
    expect(t.takeException(), isNull);
  });
}
