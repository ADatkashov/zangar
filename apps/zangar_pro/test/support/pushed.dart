import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';

/// Shows [child] as a pushed route over an empty page, so the capture carries
/// the real AppBar back arrow the user sees (a bare `home:` screen has none).
class Pushed extends StatefulWidget {
  const Pushed(this.child, {super.key});
  final Widget child;

  @override
  State<Pushed> createState() => _PushedState();
}

class _PushedState extends State<Pushed> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => widget.child));
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// Picks service or material on the position sheet. The shared segmented control takes no keys, so the segment is
/// found by its place, which holds in every language.
Future<void> tapLineKind(WidgetTester t, String kind) => t.tap(
  find
      .descendant(of: find.byType(ZV31Segmented<EstimateLineKind>), matching: find.byType(InkWell))
      .at(kind == 'line-kind-service' ? 0 : 1),
);

/// Adds a priced line through the real line screen (editor must be visible).
Future<void> addEstimateLine(WidgetTester t, String kindKey, String title, String price) async {
  await t.ensureVisible(find.byKey(const Key('est-add-line')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('est-add-line')));
  await t.pumpAndSettle();
  await tapLineKind(t, kindKey);
  await t.enterText(find.byKey(const Key('line-title')), title);
  await t.enterText(find.byKey(const Key('line-price')), price);
  await t.tap(find.byKey(const Key('line-save')));
  await t.pumpAndSettle();
}
