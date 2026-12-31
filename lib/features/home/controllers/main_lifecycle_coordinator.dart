import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ai/ai_provider.dart';
import '../../../core/ai/models/ai_attachment.dart';
import '../../../core/contracts/settings_contracts.dart';
import '../../../core/services/hitokoto_service.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/services/share_intent_service.dart';
import '../../../core/services/update_service.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/state/widget_action_provider.dart';
import '../providers/home_hooks.dart';
import '../widgets/quick_action_router.dart';

const String _kLastSeenGuideVersionKey = 'last_seen_onboarding_guide_version';
const int _kCurrentOnboardingGuideVersion = 2;

/// Coordinates side effects and app lifecycle events for [MainScaffold].
///
/// Handles hitokoto loading, update checks, onboarding/cloud-sync prompts,
/// home widget deep-link actions, and notification rescheduling on resume.
class MainLifecycleCoordinator {
  MainLifecycleCoordinator({
    required this.ref,
    required this.getContext,
    required this.isMounted,
    required this.onSwitchTab,
    required this.onHitokotoChanged,
  });

  final WidgetRef ref;
  final BuildContext Function() getContext;
  final bool Function() isMounted;
  final void Function(int index) onSwitchTab;
  final void Function(String? hitokoto) onHitokotoChanged;

  DateTime _lastReschedule = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastResumeCloudCheck = DateTime.fromMillisecondsSinceEpoch(0);
  bool _promptPushed = false;
  bool _guideCheckedThisSession = false;

  bool get isPromptPushed => _promptPushed;

  void resetPromptPushed() {
    _promptPushed = false;
  }

  /// Initializes startup side effects: hitokoto, widget actions, guide check,
  /// and delayed update check.
  void init() {
    _initHitokoto();
    ShareIntentService.setSharedAttachmentsListener(_handleIncomingAttachments);

    // 桌面小组件点进来时，取原生暂存的动作并路由；同时检查开始引导更新
    WidgetsBinding.instance.addPostFrameCallback((_) {
      consumeWidgetAction();
      _consumeInitialSharedAttachments();
      checkOnboardingGuide();
    });

    // 延迟检查更新，避免干扰启动
    Future.delayed(const Duration(seconds: 3), () {
      if (isMounted()) {
        ref.read(updateServiceProvider).checkUpdate(getContext());
      }
    });
  }

  /// Releases platform listeners when [MainScaffold] disposes.
  void dispose() {
    ShareIntentService.setSharedAttachmentsListener(null);
  }

  /// Handles foreground/background lifecycle transitions.
  void handleAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _maybeRescheduleOnResume();
      _maybePullCloudBackupOnResume();
      // 从桌面小组件点进来时（App 活着走 onNewIntent），这里取走暂存动作并路由；
      // 冷启动路径仍由 initState 的 postFrame 消费。
      consumeWidgetAction();
      _consumeInitialSharedAttachments();
    } else if (state == AppLifecycleState.paused) {
      // 当应用切入后台时，若有未同步的离线修改，立刻触发一次同步
      ref.read(homeSyncCloudBackupProvider)?.call();
    }
  }

  Future<void> _consumeInitialSharedAttachments() async {
    final items = await ShareIntentService.consumeInitialSharedAttachments();
    if (items.isNotEmpty) {
      _handleIncomingAttachments(items);
    }
  }

  void _handleIncomingAttachments(List<AiAttachment> items) {
    if (!isMounted() || items.isEmpty) return;
    ref.read(aiAssistantProvider.notifier).addDraftAttachments(items);
    ref.read(aiOverlayOpenProvider.notifier).setOpen(true);
  }

  void _maybePullCloudBackupOnResume() {
    final now = DateTime.now();
    if (now.difference(_lastResumeCloudCheck) < const Duration(minutes: 2)) {
      return;
    }
    _lastResumeCloudCheck = now;
    ref.read(homePullCloudBackupIfNeededProvider)?.call();
  }

  /// 检查是否需要给已登录用户展示本次更新的「开始引导」
  Future<void> checkOnboardingGuide() async {
    if (_guideCheckedThisSession) return;
    _guideCheckedThisSession = true;

    final authState = ref.read(authStateProvider);
    if (!authState.hasAccount) return;
    if (_promptPushed || ref.read(homeCloudSyncPromptPendingProvider)) return;

    try {
      final getLastSeen = ref.read(homeGetLastSeenGuideVersionProvider);
      if (getLastSeen == null) return;
      final lastSeen = await getLastSeen(_kLastSeenGuideVersionKey);
      if (lastSeen < _kCurrentOnboardingGuideVersion) {
        if (!isMounted()) return;
        // 等待界面首帧过渡稳定
        await Future.delayed(const Duration(milliseconds: 300));
        if (!isMounted() ||
            _promptPushed ||
            ref.read(homeCloudSyncPromptPendingProvider)) {
          return;
        }
        _promptPushed = true;
        try {
          await getContext().push('/cloud_sync_prompt');
        } finally {
          _promptPushed = false;
        }
      }
    } catch (e) {
      debugPrint('⚠️ 检查引导版本失败: $e');
    }
  }

  Future<void> _initHitokoto() async {
    final hitokotoService = HitokotoService();
    final cached = await hitokotoService.getCachedHitokoto();
    if (isMounted() && cached != null) {
      onHitokotoChanged(cached);
    }

    try {
      final fresh = await hitokotoService.prefetchNextHitokoto();
      if (isMounted() && fresh != null) {
        onHitokotoChanged(fresh);
      }
    } catch (_) {
      // 失败静默使用缓存或缺省
    }
  }

  /// 消费小组件点击动作：agenda/homework 切 tab，功能 id 打开对应页面
  Future<void> consumeWidgetAction() async {
    try {
      final action = await HomeWidgetService().consumeInitialWidgetAction();
      if (action != null && action.isNotEmpty && isMounted()) {
        ref.read(widgetActionProvider.notifier).setAction(action);
      }
    } catch (_) {}
  }

  /// 消费小组件点击动作：agenda/homework 切 tab，功能 id 打开对应页面。
  /// 未登录时功能动作不清零，先弹登录，登录成功后由 auth 监听接力跳转。
  Future<void> handleWidgetAction(String action) async {
    if (action == 'agenda') {
      if (isMounted()) onSwitchTab(1);
      ref.read(widgetActionProvider.notifier).setAction(null);
    } else if (action == 'homework') {
      if (isMounted()) onSwitchTab(2);
      ref.read(widgetActionProvider.notifier).setAction(null);
    } else if (HomeWidgetService.isSupportedWidgetAction(action)) {
      final authed =
          ref.read(authStateProvider).status == AuthStatus.authenticated;
      if (!authed) {
        // 未登录（含游客）：先走登录流程，动作保留，登录成功后继续
        if (isMounted()) await openFunctionById(getContext(), ref, action);
        return;
      }
      if (isMounted()) onSwitchTab(0);
      // 等 tab 切回主页后再打开功能页，避免动画冲突
      await Future.delayed(const Duration(milliseconds: 350));
      if (!isMounted()) return;
      await openFunctionById(getContext(), ref, action);
      ref.read(widgetActionProvider.notifier).setAction(null);
    } else {
      ref.read(widgetActionProvider.notifier).setAction(null);
    }
  }

  /// 把同步推荐页推到顶层（全屏弹窗），避免被主页/登录残留路由盖住。
  void pushCloudSyncPrompt() {
    if (_promptPushed) return;
    _promptPushed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!isMounted()) return;
        if (!ref.read(homeCloudSyncPromptPendingProvider)) return;
        await getContext().push('/cloud_sync_prompt');
      } finally {
        _promptPushed = false;
      }
    });
  }

  Future<void> _maybeRescheduleOnResume() async {
    // 节流：5分钟内不重复重调度，避免频繁 cancelAll
    final now = DateTime.now();
    if (now.difference(_lastReschedule).inMinutes < 5) return;
    _lastReschedule = now;
    try {
      await Future.delayed(const Duration(milliseconds: 300));
      if (!isMounted()) return;
      await ref.read(notificationReschedulerProvider).rescheduleNotifications();
    } catch (_) {}
  }
}
