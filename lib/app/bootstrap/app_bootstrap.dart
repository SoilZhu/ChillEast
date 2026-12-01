import 'dart:async';

import 'package:flutter/foundation.dart';

import 'startup_tasks.dart';

/// 应用启动编排。
///
/// 按"是否阻塞首帧"拆成两个阶段，入口 main 只负责调用，不感知具体实现：
///
/// * [initialize]：首帧前必须完成的轻量工作（渲染与鉴权依赖）。
/// * [initializeAfterFirstFrame]：不影响渲染的平台插件工作，首帧后再跑。
///
/// 两个阶段都使用 single-flight 缓存（与 DioClient 的惯例一致）：即使被
/// 重复调用或热重载触发，也只会真正执行一次，避免 WorkManager 重复注册、
/// 通知渠道重复创建、埋点重复上报等副作用。失败时会清空缓存以便重试。
///
/// 本类只依赖 [StartupTasks]，不再直接引用任何具体服务。
class AppBootstrap {
  AppBootstrap(this.tasks);

  /// 按列表顺序执行的启动任务集合。
  final StartupTasks tasks;

  Future<void>? _initializeFuture;
  Future<void>? _afterFirstFrameFuture;

  /// 首帧前的轻量初始化。重复调用（含并发）会复用同一个 future。
  Future<void> initialize() {
    final pending = _initializeFuture ??= _runBeforeFirstFrame();
    return pending.catchError((Object error, StackTrace stack) {
      // 仅当守卫仍指向本次执行时才清空，避免误清新发起的一次执行。
      if (identical(_initializeFuture, pending)) {
        _initializeFuture = null;
      }
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<void> _runBeforeFirstFrame() async {
    // 顺序 await：图片选择器 → 日期格式化 → 网络 → 会话生命周期。
    for (final task in tasks.beforeFirstFrame) {
      await task();
    }
  }

  /// 首帧后的插件初始化。重复调用不会重复执行。
  void initializeAfterFirstFrame() {
    if (_afterFirstFrameFuture != null) return;
    final pending = _runAfterFirstFrame();
    _afterFirstFrameFuture = pending;
    unawaited(pending.catchError((Object error, StackTrace stack) {
      // fire-and-forget 的任务也需要清空守卫，允许下次调用重试。
      if (identical(_afterFirstFrameFuture, pending)) {
        _afterFirstFrameFuture = null;
      }
      // 生产任务内部均已容错，这里只兜底告警，避免未捕获的异步异常。
      debugPrint('⚠️ After-first-frame startup failed: $error');
    }));
  }

  Future<void> _runAfterFirstFrame() async {
    // 各任务相互独立；保持确定性顺序，便于排查插件初始化问题。
    for (final task in tasks.afterFirstFrame) {
      await task();
    }
  }
}
