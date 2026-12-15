import 'package:flutter/material.dart';

/// 默认头像：绿色圆形 + 姓名首字。
///
/// 与本地自定义头像、服务器头像一起工作；仅在没有可用图片时显示。
class AvatarInitial extends StatelessWidget {
  const AvatarInitial({
    super.key,
    required this.name,
    this.radius = 20,
    this.backgroundColor = const Color(0xFF09C489),
    this.foregroundColor = Colors.white,
  });

  final String name;
  final double radius;
  final Color backgroundColor;
  final Color foregroundColor;

  String get _initial {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: Text(
        _initial,
        style: TextStyle(
          color: foregroundColor,
          fontSize: radius * 0.82,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
