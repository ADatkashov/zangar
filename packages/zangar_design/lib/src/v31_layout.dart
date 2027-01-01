/// Layout helpers of the shared widgets. Render objects rather than `LayoutBuilder`, so that the widgets keep working
/// under `IntrinsicHeight` and `IntrinsicWidth`.
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// [end] sits beside [start] while it takes at most 40 % of the width; a wider one goes under it and wraps.
class ZV31EndOrBelow extends MultiChildRenderObjectWidget {
  ZV31EndOrBelow({super.key, required Widget start, required Widget end, this.centerEnd = false})
    : super(children: [start, end]);

  /// Centres [end] on [start] instead of aligning their tops.
  final bool centerEnd;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEndOrBelow(centerEnd);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderEndOrBelow).centerEnd = centerEnd;
}

const double _gap = 12;
const double _runGap = 4;
const double _endShare = 0.4;

class _Slot extends ContainerBoxParentData<RenderBox> {}

class _RenderEndOrBelow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _Slot>, RenderBoxContainerDefaultsMixin<RenderBox, _Slot> {
  _RenderEndOrBelow(this._centerEnd);

  bool _centerEnd;
  set centerEnd(bool value) {
    if (value == _centerEnd) return;
    _centerEnd = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  Size _arrange(BoxConstraints constraints, ChildLayouter layout, {bool position = false}) {
    final start = firstChild!;
    final end = lastChild!;
    final width = constraints.maxWidth;
    final beside = end.getMaxIntrinsicWidth(double.infinity) <= width * _endShare;
    final Size startSize;
    final Size endSize;
    final Offset startAt;
    final Offset endAt;
    final double height;
    if (beside) {
      endSize = layout(end, BoxConstraints(maxWidth: width * _endShare));
      startSize = layout(start, BoxConstraints.tightFor(width: math.max(0, width - endSize.width - _gap)));
      height = math.max(startSize.height, endSize.height);
      startAt = Offset(0, _centerEnd ? (height - startSize.height) / 2 : 0);
      endAt = Offset(width - endSize.width, _centerEnd ? (height - endSize.height) / 2 : 0);
    } else {
      startSize = layout(start, BoxConstraints.tightFor(width: width));
      endSize = layout(end, BoxConstraints(maxWidth: width));
      height = startSize.height + _runGap + endSize.height;
      startAt = Offset.zero;
      endAt = Offset(0, startSize.height + _runGap);
    }
    if (position) {
      (start.parentData! as _Slot).offset = startAt;
      (end.parentData! as _Slot).offset = endAt;
    }
    return constraints.constrain(Size(width, height));
  }

  @override
  void performLayout() => size = _arrange(constraints, ChildLayoutHelper.layoutChild, position: true);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _arrange(constraints, ChildLayoutHelper.dryLayoutChild);

  double _heightFor(double width) {
    final start = firstChild!;
    final end = lastChild!;
    if (!width.isFinite) {
      return math.max(start.getMaxIntrinsicHeight(width), end.getMaxIntrinsicHeight(width));
    }
    final natural = end.getMaxIntrinsicWidth(double.infinity);
    if (natural <= width * _endShare) {
      return math.max(
        start.getMaxIntrinsicHeight(math.max(0, width - natural - _gap)),
        end.getMaxIntrinsicHeight(natural),
      );
    }
    return start.getMaxIntrinsicHeight(width) + _runGap + end.getMaxIntrinsicHeight(width);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(firstChild!.getMinIntrinsicWidth(height), lastChild!.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild!.getMaxIntrinsicWidth(height) + _gap + lastChild!.getMaxIntrinsicWidth(height);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Lays [child] out as wide as its longest word needs and scales it down to fit, so a word is never broken in the
/// middle in a narrow tile at large text.
class ZV31WholeWords extends SingleChildRenderObjectWidget {
  const ZV31WholeWords({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWholeWords();
}

class _RenderWholeWords extends RenderProxyBox {
  double _scale = 1;

  /// The width the child is laid out in for a box of [width].
  double _childWidth(double width) => math.max(width, child!.getMinIntrinsicWidth(double.infinity));

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final childWidth = _childWidth(width);
    child!.layout(BoxConstraints(minWidth: childWidth, maxWidth: childWidth), parentUsesSize: true);
    _scale = childWidth > 0 ? width / childWidth : 1;
    size = constraints.constrain(Size(width, child!.size.height * _scale));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    final childWidth = _childWidth(width);
    final height = child!.getDryLayout(BoxConstraints(minWidth: childWidth, maxWidth: childWidth)).height;
    return constraints.constrain(Size(width, childWidth > 0 ? height * width / childWidth : height));
  }

  double _heightFor(double width) {
    if (!width.isFinite) return child!.getMaxIntrinsicHeight(width);
    final childWidth = _childWidth(width);
    return childWidth > 0 ? child!.getMaxIntrinsicHeight(childWidth) * width / childWidth : 0;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  @override
  void paint(PaintingContext context, Offset offset) => context.pushTransform(
    needsCompositing,
    offset,
    Matrix4.diagonal3Values(_scale, _scale, 1),
    (context, offset) => context.paintChild(child!, offset),
  );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.scaleByDouble(_scale, _scale, 1, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;
}
