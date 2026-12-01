import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

Widget _buildSlideUpTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  const begin = Offset(0.0, 0.05);
  const end = Offset.zero;
  const curve = Curves.easeOutCubic;

  final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));

  return FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: animation.drive(tween),
      child: child,
    ),
  );
}

Widget _buildSlideHorizontalTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  const begin = Offset(0.08, 0.0);
  const end = Offset.zero;
  const curve = Curves.easeOutCubic;

  final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));

  return FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: animation.drive(tween),
      child: child,
    ),
  );
}

/// 创建一个从下方弹出的淡入淡出路由
Route<T> createSlideUpRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: _buildSlideUpTransition,
    // 移除硬编码的白色背景，改为透明或默认，防止深色模式闪烁
    barrierColor: null,
    opaque: true,
  );
}

/// 创建一个从右侧滑入、向右侧滑出的淡入淡出路由（左滑淡入，右滑淡出）
Route<T> createSlideHorizontalRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: _buildSlideHorizontalTransition,
    barrierColor: null,
    opaque: true,
  );
}

/// 为 GoRouter 创建从下方弹出的淡入淡出页面
CustomTransitionPage<T> buildSlideUpPage<T>({
  required LocalKey key,
  required Widget child,
  bool fullscreenDialog = false,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    fullscreenDialog: fullscreenDialog,
    transitionsBuilder: _buildSlideUpTransition,
    barrierColor: null,
    opaque: true,
  );
}

/// 为 GoRouter 创建从右侧滑入、向右侧滑出的淡入淡出页面
CustomTransitionPage<T> buildSlideHorizontalPage<T>({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionsBuilder: _buildSlideHorizontalTransition,
    barrierColor: null,
    opaque: true,
  );
}
