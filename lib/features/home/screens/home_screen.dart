import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router/app_navigator.dart';
import '../../exam/providers/exam_provider.dart';
import '../../homework/providers/homework_provider.dart';
import '../../leave/providers/leave_cache_provider.dart';
import '../../library/providers/library_provider.dart';
import '../../profile/providers/appearance_provider.dart';
import '../../timetable/models/course_model.dart';
import '../../timetable/providers/timetable_status_provider.dart';
import '../../workspace/providers/electricity_cache_provider.dart';
import '../controllers/home_side_effects.dart';
import '../controllers/home_split_navigation.dart';
import '../controllers/home_timetable_loader.dart';
import '../utils/feed_sorter.dart';
import '../widgets/home_balance_section.dart';
import '../widgets/home_homework_section.dart';
import '../widgets/home_leave_section.dart';
import '../widgets/home_library_seat_section.dart';
import '../widgets/home_questionnaire_section.dart';
import '../widgets/home_quick_actions_section.dart';
import '../widgets/home_repair_section.dart';
import '../widgets/home_timetable_preview_section.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final Function(int)? onNavigateToTab;

  const HomeScreen({super.key, this.onNavigateToTab});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<CourseModel> _todayCourses = [];
  bool _isLoadingTimetable = false;
  bool _isShowingTomorrow = false;
  // 预览的目标日期（22 点后为明天），作业按此日期匹配截止时间
  DateTime _previewDate = DateTime.now();
  final HomeWidgetSyncThrottler _widgetSyncThrottler =
      HomeWidgetSyncThrottler();
  Widget? _embeddedScreen;
  String? _selectedActionId;
  bool _isTransitioningToRoute = false;

  void _safeNavigate(BuildContext context, Widget screen, {String? id}) {
    if (canHomeSplitScreen(context)) {
      setState(() {
        _embeddedScreen = screen;
        _selectedActionId = id;
      });
      return;
    }

    AppNavigator.push(
      context,
      '/_screen',
      extra: screen,
      fallbackBuilder: (_) => screen,
    );
  }

  @override
  void initState() {
    super.initState();
    _loadPreviewCourses();
    prewarmPaymentCode(ref);
  }

  /// 加载预览课程（晚上10点后展示明天，0点后恢复今天）
  Future<void> _loadPreviewCourses() async {
    setState(() {
      _isLoadingTimetable = true;
    });

    try {
      final result = await HomeTimetableLoader.loadPreviewCourses();
      if (!mounted) return;
      setState(() {
        _todayCourses = result.courses;
        if (result.isShowingTomorrow != null) {
          _isShowingTomorrow = result.isShowingTomorrow!;
        }
        if (result.previewDate != null) {
          _previewDate = result.previewDate!;
        }
      });
    } catch (_) {
      // 静默失败
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingTimetable = false;
        });
      }
      _widgetSyncThrottler.syncDebounced();
    }
  }

  @override
  Widget build(BuildContext context) {
    // 监听全局课表状态刷新（云备份恢复/后台同步完成），立即重载预览课程
    ref.listen(timetableStatusProvider, (_, __) {
      if (mounted) {
        _loadPreviewCourses();
      }
    });

    // 作业后到时也同步一次小组件（与课表加载时的同步共用 30 秒节流）
    ref.listen(homeworkProvider, (previous, next) {
      next.whenData((list) {
        if (list.isNotEmpty && !_isLoadingTimetable && mounted) {
          _widgetSyncThrottler.syncDebounced();
        }
      });
    });

    final orderedSectionIds = _resolveOrderedSectionIds();
    final builtWidgets = <Widget>[];
    for (final sectionId in orderedSectionIds) {
      final section = _buildFeedSection(sectionId, context);
      if (section != null) {
        builtWidgets.add(section);
      }
    }

    return HomeResponsiveFeedLayout(
      feedWidgets: builtWidgets,
      embeddedScreen: _embeddedScreen,
      selectedActionId: _selectedActionId,
      isTransitioningToRoute: _isTransitioningToRoute,
      onStartTransitionToRoute: () => _isTransitioningToRoute = true,
      onCompleteTransitionToRoute: () {
        setState(() {
          _embeddedScreen = null;
          _selectedActionId = null;
          _isTransitioningToRoute = false;
        });
      },
      onClearEmbedded: () {
        setState(() {
          _embeddedScreen = null;
          _selectedActionId = null;
        });
      },
    );
  }

  List<String> _resolveOrderedSectionIds() {
    final appearance = ref.watch(appearanceProvider);
    final manualOrder = appearance.feedItems
        .where((e) => e.isVisible)
        .map((e) => e.id)
        .toList();
    if (!appearance.feedAutoSort) {
      return manualOrder;
    }

    final reserves = ref.watch(cachedLibraryReserveProvider).valueOrNull ?? [];
    final leaves = ref.watch(leaveCacheProvider).valueOrNull ?? [];
    final exams = ref.watch(examProvider).valueOrNull ?? [];
    final homeworks = ref.watch(homeworkProvider).valueOrNull ?? [];
    final eleState = ref.watch(electricityCacheProvider);

    return FeedSorter.sortFeedItems(
      autoSort: true,
      manualOrder: manualOrder,
      hasLibraryP0: FeedSorter.checkLibraryP0(reserves: reserves),
      hasLeaveP1: FeedSorter.checkLeaveP1(leaves: leaves),
      hasAgendaP2: FeedSorter.checkAgendaP2(
        courses: _todayCourses,
        exams: exams,
        previewDate: _previewDate,
      ),
      hasHomeworkP3: FeedSorter.checkHomeworkP3(homeworks: homeworks),
      hasBalanceP4: FeedSorter.checkBalanceP4(
        balances: eleState.balances,
        balanceInfo: eleState.balanceInfo,
      ),
    );
  }

  Widget? _buildFeedSection(String sectionId, BuildContext context) {
    void onNavigate(Widget screen, {String? id}) =>
        _safeNavigate(context, screen, id: id);

    switch (sectionId) {
      case 'feed_quick':
        return HomeQuickActionsSection(
          selectedActionId: _selectedActionId,
          onNavigate: onNavigate,
          onNavigateToTab: (index) => _navigateToTab(index),
        );
      case 'feed_library':
        if (!HomeLibrarySeatSection.hasContent(ref)) return null;
        return HomeLibrarySeatSection(onNavigate: onNavigate);
      case 'feed_agenda':
        if (!HomeTimetablePreviewSection.hasContent(
          ref,
          isLoading: _isLoadingTimetable,
          courses: _todayCourses,
          previewDate: _previewDate,
        )) {
          return null;
        }
        return HomeTimetablePreviewSection(
          isLoading: _isLoadingTimetable,
          isShowingTomorrow: _isShowingTomorrow,
          previewDate: _previewDate,
          courses: _todayCourses,
          onMoreTap: () => _navigateToTab(1),
        );
      case 'feed_homework':
        if (!HomeHomeworkSection.hasContent(ref)) return null;
        return HomeHomeworkSection(
          onNavigateToTab: (index) => _navigateToTab(index),
        );
      case 'feed_questionnaire':
        if (!HomeQuestionnaireSection.hasContent(ref)) return null;
        return HomeQuestionnaireSection(onNavigate: onNavigate);
      case 'feed_leave':
        if (!HomeLeaveSection.hasContent(ref)) return null;
        return HomeLeaveSection(onNavigate: onNavigate);
      case 'feed_repair':
        if (!HomeRepairSection.hasContent(ref)) return null;
        return HomeRepairSection(onNavigate: onNavigate);
      case 'feed_balance':
        if (!HomeBalanceSection.hasContent(ref)) return null;
        return HomeBalanceSection(
          selectedActionId: _selectedActionId,
          onNavigate: onNavigate,
        );
      default:
        return null;
    }
  }

  void _navigateToTab(int index) {
    if (widget.onNavigateToTab != null) {
      widget.onNavigateToTab!(index);
    }
  }
}
