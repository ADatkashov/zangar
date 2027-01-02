import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

void main() {
  testWidgets('under the V3.1 theme the direction switch has labels only and still selects', (tester) async {
    final picked = <WorkspaceDomain>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: zangarV31Theme(ZV31Family.work, Brightness.light),
        home: Scaffold(
          body: DomainSegmentedControl(
            domains: const [WorkspaceDomain.homeServices, WorkspaceDomain.beauty],
            selected: WorkspaceDomain.homeServices,
            onSelected: picked.add,
          ),
        ),
      ),
    );
    expect(find.byType(ZV31Segmented<WorkspaceDomain>), findsOneWidget);
    expect(find.byType(Icon), findsNothing);
    await tester.tap(find.byKey(Key('domain-${WorkspaceDomain.homeServices.id}')));
    await tester.tap(find.byKey(Key('domain-${WorkspaceDomain.beauty.id}')));
    expect(picked, [WorkspaceDomain.beauty]);
  });
}
