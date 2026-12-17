import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A column in which the child at [fill] takes the height that is left over when
/// the column has to be taller than its children (its minimum height).
///
/// Unlike a Column with an Expanded, it works inside a scroll view: without room
/// to spare every child keeps its own height, and the column grows past the
/// minimum. The filling child is told through its own minimum height.
class FillColumn extends MultiChildRenderObjectWidget {
    final int fill;

    const FillColumn({ super.key, required this.fill, required super.children });

    @override
    RenderObject createRenderObject(BuildContext context) => _RenderFillColumn(fill);

    @override
    void updateRenderObject(BuildContext context, covariant RenderObject renderObject) => (renderObject as _RenderFillColumn).fill = fill;
}

class _ParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderFillColumn extends RenderBox with ContainerRenderObjectMixin<RenderBox, _ParentData>, RenderBoxContainerDefaultsMixin<RenderBox, _ParentData> {
    _RenderFillColumn(this._fill);

    int _fill;
    set fill(int value) {
        if (value == _fill) return;
        _fill = value;
        markNeedsLayout();
    }

    @override
    void setupParentData(RenderBox child) {
        if (child.parentData is! _ParentData) child.parentData = _ParentData();
    }

    @override
    void performLayout() {
        final children = getChildrenAsList();
        final own = BoxConstraints.tightFor(width: constraints.maxWidth);

        double others = 0;
        for (int i = 0; i < children.length; i++) {
            if (i == _fill) continue;
            children[i].layout(own, parentUsesSize: true);
            others += children[i].size.height;
        }
        children[_fill].layout(own.copyWith(minHeight: math.max(0, constraints.minHeight - others)), parentUsesSize: true);

        double y = 0;
        for (final child in children) {
            (child.parentData! as _ParentData).offset = Offset(0, y);
            y += child.size.height;
        }
        size = constraints.constrain(Size(constraints.maxWidth, y));
    }

    @override
    void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

    @override
    bool hitTestChildren(BoxHitTestResult result, { required Offset position }) => defaultHitTestChildren(result, position: position);
}
