import 'package:flutter/material.dart';

/// 自定义顶部滑动指示器，圆角朝下
class MD2TopIndicator extends Decoration {
  final double indicatorHeight;
  final Color color;
  final double radius;

  const MD2TopIndicator({
    this.indicatorHeight = 3,
    required this.color,
    this.radius = 3,
  });

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _MD2Painter(this, onChanged);
  }
}

class _MD2Painter extends BoxPainter {
  final MD2TopIndicator decoration;

  _MD2Painter(this.decoration, VoidCallback? onChanged) : super(onChanged);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    assert(configuration.size != null);

    final rect =
        offset & Size(configuration.size!.width, decoration.indicatorHeight);
    final paint = Paint()
      ..color = decoration.color
      ..style = PaintingStyle.fill;

    // 绘制圆角朝下的横条（顶部两个角是直角，底部两个角是圆角）
    final rrect = RRect.fromLTRBAndCorners(
      rect.left,
      rect.top,
      rect.right,
      rect.bottom,
      bottomLeft: Radius.circular(decoration.radius),
      bottomRight: Radius.circular(decoration.radius),
    );

    canvas.drawRRect(rrect, paint);
  }
}
