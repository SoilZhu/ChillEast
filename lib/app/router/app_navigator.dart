import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ai/ai_provider.dart';
import '../../core/utils/route_utils.dart';
import 'app_nav_page_info.dart';
import 'app_route_registry.dart';

export 'app_nav_page_info.dart';
export 'app_route_registry.dart';

/// 全局应用页面导航管理器
class AppNavigator {
  /// 全局根 Navigator 键，绑定到 GoRouter
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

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

  /// 通过 GoRouter 导航到指定路径；在无 GoRouter 的隔离测试环境中回退到 Navigator。
  static Future<T?> push<T>(
    BuildContext context,
    String location, {
    Object? extra,
    WidgetBuilder? fallbackBuilder,
  }) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      return router.push<T>(location, extra: extra);
    }
    if (fallbackBuilder != null) {
      return Navigator.of(context).push<T>(
        createSlideHorizontalRoute<T>(fallbackBuilder(context)),
      );
    }
    return Future.value(null);
  }

  /// 返回应用首页根路由；在无 GoRouter 的隔离测试环境中回退到 popUntil。
  static void popToRoot(BuildContext context, {String rootLocation = '/home'}) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(rootLocation);
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// 执行打开页面逻辑
  static Future<bool> openPage(
    String page, {
    Map<String, dynamic>? params,
  }) async {
    final pageId = normalizePageId(page);
    if (pageId == null) return false;

    final info = pages[pageId];
    if (info == null) return false;

    final context = navigatorKey.currentContext;
    if (context != null) {
      // 1. 关闭 AI 模式悬浮层
      try {
        ProviderScope.containerOf(context, listen: false)
            .read(aiOverlayOpenProvider.notifier)
            .setOpen(false);
      } catch (_) {
        // 单元测试等无 ProviderScope 环境下忽略
      }

      // 2. 优先使用 GoRouter 路由
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        if (info.isTab) {
          router.go('/${info.id}');
          return true;
        }
        router.push('/${info.id}', extra: params);
        return true;
      }

      // 3. 回退到传统 Navigator（如无 GoRouter 的测试环境）
      if (info.isTab && info.tabIndex != null) {
        final nav = navigatorKey.currentState;
        if (nav != null && nav.canPop()) {
          nav.popUntil((route) => route.isFirst);
        }
        return true;
      }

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
