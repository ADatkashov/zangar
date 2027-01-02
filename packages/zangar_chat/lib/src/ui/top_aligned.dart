import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Starts a short thread at the top: a reversed scroll view whose content is shorter than the room it has gets a
/// viewport of the content's height only. A long one keeps the whole room, so scrolling behaves as it did.
class TopAlignedScrollView extends CustomScrollView {
  const TopAlignedScrollView({
    super.key,
    super.controller,
    super.reverse,
    super.center,
    super.keyboardDismissBehavior,
    super.physics,
    super.slivers,
  });

  @override
  Widget buildViewport(BuildContext context, ViewportOffset offset, AxisDirection axisDirection, List<Widget> slivers) =>
      _TopAligned(child: super.buildViewport(context, offset, axisDirection, slivers));
}

class _TopAligned extends SingleChildRenderObjectWidget {
  const _TopAligned({required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTopAligned();

  // The viewport does not tell its parent that its content changed, so every rebuild measures again.
  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => renderObject.markNeedsLayout();
}

class _RenderTopAligned extends RenderProxyBox {
  @override
  void performLayout() {
    size = constraints.biggest;
    final viewport = child! as RenderViewport;
    viewport.layout(BoxConstraints.tight(size), parentUsesSize: true);
    var content = 0.0;
    viewport.visitChildren((sliver) => content += (sliver as RenderSliver).geometry!.scrollExtent);
    if (content < size.height) {
      viewport.layout(BoxConstraints.tight(Size(size.width, content)), parentUsesSize: true);
    }
  }
}
