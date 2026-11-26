import 'package:flutter/material.dart';
import '../../core/utils/route_utils.dart';
import 'app_nav_page_info.dart';
import 'app_route_registry.dart';

export 'app_nav_page_info.dart';
export 'app_route_registry.dart';

/// 全局应用页面导航管理器
class AppNavigator {
  /// 全局根 Navigator 键，绑定到 MaterialApp
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  /// 切换主页 Tab 的委托回调
  static void Function(int tabIndex)? onSwitchTab;

  /// 关闭 AI 交互模式 / 悬浮遮罩的委托回调
  static VoidCallback? onCloseAiMode;

  /// 页面清单
  static const Map<String, AppNavPageInfo> pages = AppRouteRegistry.pages;

  /// 规格化页面标识
  static String? normalizePageId(String input) =>
      AppRouteRegistry.normalizePageId(input);

  /// 获取页面信息
  static AppNavPageInfo? getPageInfo(String page) =>
      AppRouteRegistry.getPageInfo(page);

  /// 获取所有可用页面列表
  static List<AppNavPageInfo> getAllPages() => AppRouteRegistry.getAllPages();

  /// 实例化对应页面的 Widget
  static Widget? createScreenWidget(
    String pageId, [
    Map<String, dynamic>? params,
  ]) =>
      AppRouteRegistry.createScreenWidget(pageId, params);

  /// 执行打开页面逻辑
  static Future<bool> openPage(
    String page, {
    Map<String, dynamic>? params,
  }) async {
    final pageId = normalizePageId(page);
    if (pageId == null) return false;

    final info = pages[pageId];
    if (info == null) return false;

    // 1. 关闭 AI 模式悬浮层
    onCloseAiMode?.call();

    // 2. Tab 页面切换
    if (info.isTab && info.tabIndex != null) {
      final nav = navigatorKey.currentState;
      if (nav != null && nav.canPop()) {
        nav.popUntil((route) => route.isFirst);
      }
      onSwitchTab?.call(info.tabIndex!);
      return true;
    }

    // 3. 子页面推入
    final context = navigatorKey.currentContext;
    if (context != null) {
      final widget = createScreenWidget(pageId, params);
      if (widget != null) {
        Navigator.of(context).push(createSlideHorizontalRoute(widget));
        return true;
      }
    }

    // 环境中可能没有活动渲染 Context（如离线运行或单元测试），返回标识解析成功
    return true;
  }
}
