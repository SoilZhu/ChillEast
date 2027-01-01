import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/platform/platform_info.dart';
import '../../../core/platform/pwa_install_helper.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/utils/l10n_extension.dart';
import '../providers/cloud_sync_prompt_controller.dart';
import '../widgets/cloud_sync_step_page.dart';
import '../widgets/home_widget_preview_showcase.dart';
import '../widgets/onboarding_plugin_step.dart';

export '../providers/cloud_sync_prompt_controller.dart'
    show
        CloudSyncInitialSettings,
        CloudSyncSettingsHook,
        cloudSyncPromptPendingProvider,
        cloudSyncSettingsHookProvider;

/// 登录后个性化功能与同步推荐配置向导：
/// 涵盖云备份同步、课表自动同步、上课提醒、作业提醒、图书馆提醒、课表订阅等设置。
class CloudSyncPromptScreen extends ConsumerStatefulWidget {
  const CloudSyncPromptScreen({super.key});

  /// 当前引导流程版本号。每次重大引导升级/加步时自增，
  /// 使得所有已登录用户在更新后均能弹出浏览一次。
  static const int kCurrentOnboardingGuideVersion =
      CloudSyncPromptController.currentGuideVersion;
  static const String kLastSeenGuideVersionKey =
      CloudSyncPromptController.lastSeenGuideVersionKey;

  /// 带有下往上淡入动画的全屏弹窗路由
  static Route route() {
    return PageRouteBuilder(
      fullscreenDialog: true,
      pageBuilder: (context, animation, secondaryAnimation) =>
          const CloudSyncPromptScreen(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 0.1);
        const end = Offset.zero;
        const curve = Curves.easeOutCubic;

        final offsetAnimation = animation
            .drive(Tween(begin: begin, end: end).chain(CurveTween(curve: curve)));
        final fadeAnimation = animation.drive(Tween<double>(begin: 0.0, end: 1.0));

        return FadeTransition(
          opacity: fadeAnimation,
          child: SlideTransition(
            position: offsetAnimation,
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 400),
    );
  }

  @override
  ConsumerState<CloudSyncPromptScreen> createState() =>
      _CloudSyncPromptScreenState();
}

class _CloudSyncPromptScreenState
    extends ConsumerState<CloudSyncPromptScreen> {
  final PageController _pageController = PageController();
  bool _isPinWidgetSupported = false;

  static bool get _showPwaStep => kIsWeb;
  static bool get _showAndroidWidgetStep => AppPlatform.isAndroid;
  static bool get _showPluginStep => !kIsWeb;
  static int get _androidWidgetStepIndex => 6 + (_showPwaStep ? 1 : 0);
  static int get _pluginStepIndex =>
      6 + (_showPwaStep ? 1 : 0) + (_showAndroidWidgetStep ? 1 : 0);
  static int get _totalSteps =>
      7 +
      (_showPwaStep ? 1 : 0) +
      (_showAndroidWidgetStep ? 1 : 0) +
      (_showPluginStep ? 1 : 0);

  @override
  void initState() {
    super.initState();
    if (_showAndroidWidgetStep) {
      HomeWidgetService().isRequestPinWidgetSupported().then((supported) {
        if (mounted && supported != _isPinWidgetSupported) {
          setState(() => _isPinWidgetSupported = supported);
        }
      });
    }
  }

  Future<void> _showPinWidgetPicker() async {
    final l10n = context.l10n;
    final options = <(String type, String title, String size, IconData icon)>[
      ('agenda', l10n.todayAgenda, '4×2', Icons.event_note_outlined),
      ('week', l10n.tabTimetable, '4×4', Icons.calendar_view_week_outlined),
      ('quick', l10n.quickActions, '2×2', Icons.apps_rounded),
      (
        'combo',
        '${l10n.todayAgenda}和${l10n.quickActions}',
        '4×2',
        Icons.dashboard_outlined,
      ),
      ('card_balance', l10n.campusCardBalance, '2×2', Icons.credit_card_outlined),
      ('electricity', l10n.dormitoryElectricity, '2×2', Icons.bolt_outlined),
      (
        'balance_combo',
        '${l10n.campusCardBalance}和${l10n.dormitoryElectricity}',
        '4×2',
        Icons.account_balance_wallet_outlined,
      ),
    ];

    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.homeWidgetPromptTitle,
                    style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: options.length,
                  itemBuilder: (_, index) {
                    final item = options[index];
                    return ListTile(
                      leading: Icon(item.$4),
                      title: Text(item.$2),
                      trailing: Text(
                        item.$3,
                        style: Theme.of(sheetCtx).textTheme.bodySmall,
                      ),
                      onTap: () => Navigator.of(sheetCtx).pop(item.$1),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (picked == null || !mounted) return;
    await HomeWidgetService().requestPinWidget(picked);
    if (mounted) {
      _nextPage(_androidWidgetStepIndex);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    final controller = ref.read(cloudSyncPromptControllerProvider.notifier);
    if (ref.read(cloudSyncPromptControllerProvider).busy) return;
    await controller.recordGuideSeen();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.canPop()) {
        context.pop();
      }
    });
  }

  void _nextPage(int currentPage) {
    if (currentPage < _totalSteps - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _dismiss();
    }
  }

  Future<void> _runStepAndAdvance(
    int currentPage,
    Future<void> Function() action,
  ) async {
    await action();
    if (mounted) _nextPage(currentPage);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = context.l10n;
    final state = ref.watch(cloudSyncPromptControllerProvider);
    final controller = ref.read(cloudSyncPromptControllerProvider.notifier);

    final courseDurationOptions = [
      for (final m in [5, 10, 20, 30, 40, 50, 60])
        (label: l10n.notifMinutesBefore(m), value: m),
    ];
    final homeworkDurationOptions = [
      (label: l10n.notifHoursBefore('0.5'), value: 0.5),
      (label: l10n.notifHoursBefore('1'), value: 1.0),
      (label: l10n.notifHoursBefore('2'), value: 2.0),
      (label: l10n.notifHoursBefore('6'), value: 6.0),
      (label: l10n.notifHoursBefore('12'), value: 12.0),
      (label: l10n.notifHoursBefore('24'), value: 24.0),
      (label: l10n.notifHoursBefore('48'), value: 48.0),
    ];
    final libraryDurationOptions = [
      for (final m in [5, 10, 15, 20, 30, 60])
        (label: l10n.notifMinutesBefore(m), value: m),
    ];

    return PopScope(
      canPop: !state.busy,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          controller.recordGuideSeen();
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          surfaceTintColor: theme.scaffoldBackgroundColor,
          automaticallyImplyLeading: false,
          leading: state.currentPage > 0
              ? IconButton(
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: isDark ? Colors.white70 : const Color(0xFF5F6368),
                  ),
                  onPressed: state.busy
                      ? null
                      : () => _pageController.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOutCubic,
                          ),
                )
              : null,
        ),
        body: SafeArea(
          child: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            onPageChanged: controller.setCurrentPage,
            children: [
              CloudSyncStepPage(
                imageAsset: 'assets/images/sync.webp',
                title: l10n.cloudSyncPromptTitle,
                message: l10n.cloudSyncPromptMessage,
                busy: state.busy,
                onEnable: () => _runStepAndAdvance(
                  0,
                  () => controller.handleStepCloudSync(true),
                ),
                onSkip: () => _nextPage(0),
              ),
              CloudSyncStepPage(
                imageAsset: 'assets/images/sync-classtable.webp',
                title: l10n.timetableAutoSyncPromptTitle,
                message: l10n.timetableAutoSyncPromptMessage,
                busy: state.busy,
                onEnable: () => _runStepAndAdvance(
                  1,
                  () => controller.handleStepTimetableSync(true),
                ),
                onSkip: () => _nextPage(1),
              ),
              CloudSyncStepPage(
                imageAsset: 'assets/images/class-notify.webp',
                title: l10n.courseReminder,
                message: l10n.courseReminderPromptMessage,
                busy: state.busy,
                extraWidget: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CloudSyncTimeDropdown<int>(
                      labelText: l10n.courseReminderTime,
                      value: state.selectedCourseMinutes,
                      items: courseDurationOptions,
                      busy: state.busy,
                      onChanged: (val) {
                        if (val != null) {
                          controller.setSelectedCourseMinutes(val);
                        }
                      },
                    ),
                    if (state.liveSupported) ...[
                      const SizedBox(height: 12),
                      CloudSyncLiveActivityToggle(
                        value: state.useLiveActivity,
                        busy: state.busy,
                        onChanged: controller.setUseLiveActivity,
                      ),
                    ],
                  ],
                ),
                onEnable: () => _runStepAndAdvance(
                  2,
                  () => controller.handleStepCourseReminder(true),
                ),
                onSkip: () => _nextPage(2),
              ),
              CloudSyncStepPage(
                imageAsset: 'assets/images/homework-notify.webp',
                title: l10n.homeworkReminderPromptTitle,
                message: l10n.homeworkReminderPromptMessage,
                busy: state.busy,
                extraWidget: CloudSyncTimeDropdown<double>(
                  labelText: l10n.homeworkReminderTime,
                  value: state.selectedHwHours,
                  items: homeworkDurationOptions,
                  busy: state.busy,
                  onChanged: (val) {
                    if (val != null) controller.setSelectedHwHours(val);
                  },
                ),
                onEnable: () => _runStepAndAdvance(
                  3,
                  () => controller.handleStepHomeworkReminder(true),
                ),
                onSkip: () => _nextPage(3),
              ),
              CloudSyncStepPage(
                imageAsset: 'assets/images/library-notify.webp',
                title: l10n.libraryReminderPromptTitle,
                message: l10n.libraryReminderPromptMessage,
                busy: state.busy,
                extraWidget: CloudSyncTimeDropdown<int>(
                  labelText: l10n.libraryReminderTime,
                  value: state.selectedLibMinutes,
                  items: libraryDurationOptions,
                  busy: state.busy,
                  onChanged: (val) {
                    if (val != null) controller.setSelectedLibMinutes(val);
                  },
                ),
                onEnable: () => _runStepAndAdvance(
                  4,
                  () => controller.handleStepLibraryReminder(true),
                ),
                onSkip: () => _nextPage(4),
              ),
              CloudSyncStepPage(
                imageAsset: 'assets/images/sub-ics.webp',
                title: l10n.timetableSubscriptionPromptTitle,
                message: l10n.timetableSubscriptionPromptMessage,
                busy: state.busy,
                onEnable: () => _runStepAndAdvance(
                  5,
                  () => controller.handleStepTimetableSubscription(true),
                ),
                onSkip: () => _nextPage(5),
              ),
              if (_showPwaStep)
                CloudSyncStepPage(
                  imageAsset: 'assets/images/smartphone_blank_woman.webp',
                  title: '安装为应用 (PWA)',
                  message: '将自在东湖安装到桌面或主屏幕，像原生 App 一样独立窗口打开、秒速直达。',
                  busy: state.busy,
                  onEnable: () => _runStepAndAdvance(
                    6,
                    () => triggerPwaInstallWithFeedback(context),
                  ),
                  onSkip: () => _nextPage(6),
                ),
              if (_showAndroidWidgetStep)
                CloudSyncStepPage(
                  headerWidget: const HomeWidgetPreviewShowcase(),
                  title: l10n.homeWidgetPromptTitle,
                  message: l10n.homeWidgetPromptMessage,
                  busy: state.busy,
                  showSkipButton: _isPinWidgetSupported,
                  showArrowIcon: !_isPinWidgetSupported,
                  enableButtonText:
                      _isPinWidgetSupported ? l10n.add : l10n.onboardingNext,
                  onEnable: _isPinWidgetSupported
                      ? _showPinWidgetPicker
                      : () => _nextPage(_androidWidgetStepIndex),
                  onSkip: () => _nextPage(_androidWidgetStepIndex),
                ),
              if (_showPluginStep)
                CloudSyncStepPage(
                  headerWidget: const OnboardingPluginList(),
                  title: '添加插件',
                  message: '社区插件由第三方维护，安全性未经官方验证，请谨慎安装。',
                  busy: state.busy,
                  showSkipButton: false,
                  showArrowIcon: true,
                  enableButtonText: l10n.onboardingNext,
                  onEnable: () => _nextPage(_pluginStepIndex),
                  onSkip: () => _nextPage(_pluginStepIndex),
                ),
              CloudSyncStepPage(
                imageAsset: 'assets/images/done.webp',
                title: l10n.postLoginDoneTitle,
                message: l10n.postLoginDoneMessage,
                busy: state.busy,
                bottomLeadingWidget: const CloudSyncAnalyticsNote(),
                showSkipButton: true,
                showArrowIcon: false,
                enableButtonText: l10n.allow,
                onEnable: () async {
                  await controller.handleStepAnalytics(true);
                  await _dismiss();
                },
                onSkip: () async {
                  await controller.handleStepAnalytics(false);
                  await _dismiss();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
