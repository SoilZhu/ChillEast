import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/timetable_agenda_controller.dart';
import '../models/course_model.dart';
import '../models/timetable_rule_model.dart';
import '../providers/timetable_status_provider.dart';
import '../services/timetable_rule_service.dart';
import '../services/timetable_service.dart';
import '../services/timetable_storage.dart';
import '../utils/course_color_utils.dart';
import '../utils/ics_parser.dart';
import '../widgets/empty_timetable_state.dart';
import '../widgets/timetable_agenda_view.dart';
import '../widgets/timetable_rule_dialogs.dart';
import '../widgets/timetable_sub_header.dart';
import '../widgets/weekly_calendar_view.dart';
import '../../exam/models/exam_schedule_model.dart';
import '../../exam/providers/exam_provider.dart';
import '../../homework/models/homework_model.dart';
import '../../homework/providers/homework_provider.dart';
import '../../profile/providers/settings_provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/login_required_placeholder.dart';

export '../widgets/timetable_sub_header.dart' show MD2Indicator;

class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({super.key});

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen>
    with SingleTickerProviderStateMixin {
  final TimetableStorage _storage = TimetableStorage();
  late TabController _tabController;
  final ScrollController _agendaScrollController = ScrollController();
  final GlobalKey<WeeklyCalendarViewState> _weeklyKey = GlobalKey();

  List<CourseModel> _courses = [];
  bool _isLoading = false;
  String? _errorMessage;
  DateTime? _firstWeekMonday;
  bool _hasLocalTimetable = false;

  // 用于日程视图的全局列表
  List<MapEntry<DateTime, List<CourseModel>>> _agendaTimeline = [];
  int _todayIndex = -1;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // 监听标签切换，回到日程页时自动跳转到今天
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && _tabController.index == 0) {
        _scrollToToday();
      }
    });

    _loadLocalTimetable();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _agendaScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadLocalTimetable() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final hasTimetable = await _storage.hasLocalTimetable();
      if (hasTimetable) {
        // courses.json 是精确数据源（保留完整周次/节次/id），优先使用；
        // ICS 是 lossy 派生产物（拆散非连续周、重造 id），只做最后兜底。
        List<CourseModel> courses = await _storage.readCourseList();
        if (courses.isEmpty) {
          try {
            final ruleService = TimetableRuleService(storage: _storage);
            final regenerated = await ruleService.applyRulesAndRegenerate();
            if (regenerated.isNotEmpty) {
              courses = regenerated;
            } else {
              final icsContent = await _storage.readTimetable();
              if (icsContent != null) {
                courses = IcsParser.parse(icsContent);
              }
            }
          } catch (_) {
            final icsContent = await _storage.readTimetable();
            if (icsContent != null) {
              courses = IcsParser.parse(icsContent);
            }
          }
        }
        final icsContent = await _storage.readTimetable();
        if (courses.isNotEmpty || icsContent != null) {
          DateTime? firstWeekMonday;
          try {
            firstWeekMonday = await _storage.resolveFirstWeekMonday();
          } catch (_) {}

          await CourseColorUtils.init();
          CourseColorUtils.syncCourses(courses.map((c) => c.name));

          if (!mounted) return;
          setState(() {
            _courses = courses;
            _hasLocalTimetable = true;
            _firstWeekMonday = firstWeekMonday;
            _isLoading = false;
            if (_firstWeekMonday != null) {
              _generateAgendaTimeline();
            }
          });

          _scrollToToday();
        } else {
          if (!mounted) return;
          setState(() {
            _hasLocalTimetable = false;
            _isLoading = false;
          });
        }
      } else {
        List<TimetableRule> rules = [];
        try {
          rules = await _storage.readRules();
        } catch (_) {}
        if (rules.isNotEmpty) {
          try {
            await TimetableRuleService(storage: _storage)
                .applyRulesAndRegenerate();
            return _loadLocalTimetable();
          } catch (_) {}
        }
        if (!mounted) return;
        setState(() {
          _hasLocalTimetable = false;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  void _generateAgendaTimeline() {
    if (_firstWeekMonday == null) return;

    final homeworkList = ref.read(homeworkProvider).maybeWhen(
          data: (list) => list,
          orElse: () => <HomeworkModel>[],
        );
    final examList = ref.read(examProvider).maybeWhen(
          data: (list) => list,
          orElse: () => <ExamScheduleModel>[],
        );

    final result = TimetableAgendaController.buildAgendaTimeline(
      firstWeekMonday: _firstWeekMonday!,
      courses: _courses,
      homeworkList: homeworkList,
      examList: examList,
    );

    setState(() {
      _agendaTimeline = result.timeline;
      _todayIndex = result.todayIndex;
    });
  }

  void _handleTodayClick() {
    if (_tabController.index == 0) {
      _scrollToToday(animate: true);
    } else {
      _weeklyKey.currentState?.jumpToToday();
    }
  }

  void _scrollToToday({bool animate = false}) {
    if (_todayIndex < 0 || !mounted) return;

    if (_agendaScrollController.hasClients) {
      _performScroll(animate: animate);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _agendaScrollController.hasClients) {
        _performScroll(animate: animate);
      }
    });
  }

  void _performScroll({bool animate = false}) {
    final examList = ref.read(examProvider).maybeWhen(
          data: (list) => list,
          orElse: () => <ExamScheduleModel>[],
        );
    final homeworkList = ref.read(homeworkProvider).maybeWhen(
          data: (list) => list,
          orElse: () => <HomeworkModel>[],
        );

    final offset = TimetableAgendaController.computeTodayScrollOffset(
      timeline: _agendaTimeline,
      todayIndex: _todayIndex,
      firstWeekMonday: _firstWeekMonday,
      examList: examList,
      homeworkList: homeworkList,
    );

    final maxExtent = _agendaScrollController.position.maxScrollExtent;
    final minExtent = _agendaScrollController.position.minScrollExtent;
    final targetOffset = offset.clamp(minExtent, maxExtent);

    if (animate) {
      _agendaScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      _agendaScrollController.jumpTo(targetOffset);
    }
  }

  /// 手动刷新课表（不受自动同步开关影响，关闭自动同步后仍可用）
  Future<void> _handleManualRefresh() async {
    if (_isLoading) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _isLoading = true;
    });
    try {
      final service = ref.read(timetableServiceProvider);
      await service.downloadAndSaveTimetable(
        semester: AppConstants.defaultSemester,
        onProgress: (_) {},
      );

      await _loadLocalTimetable();
      ref.read(examProvider.notifier).refresh();
      ref.read(timetableStatusProvider.notifier).refresh();
      await ref.read(settingsProvider.notifier).rescheduleNotifications();

      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.timetableRefreshed),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.timetableRefreshFailed(e.toString())),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 打开课表规则修改菜单（调休 / 停课 / 手动添加课程 / 删除规则）
  void _handleModifyRulesClick() {
    TimetableRuleDialogs.showActionMenu(
      context: context,
      currentCourses: _courses,
      firstWeekMonday: _firstWeekMonday,
      onRuleApplied: () async {
        await _loadLocalTimetable();
        ref.read(timetableStatusProvider.notifier).refresh();
        await ref.read(settingsProvider.notifier).rescheduleNotifications();
      },
    );
  }

  /// 分享课表
  Future<void> _shareTimetable() async {
    if (!_hasLocalTimetable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.noTimetableToShare)),
      );
      return;
    }

    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await TimetableAgendaController.shareTimetableIcs(
        storage: _storage,
        fileNotFoundMessage: l10n.timetableFileNotFound,
        shareText: l10n.shareTimetableText,
      );
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.shareFailed(e.toString()))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(timetableStatusProvider, (_, __) {
      if (mounted) {
        _loadLocalTimetable();
      }
    });

    ref.listen(timetableSyncInProgressProvider, (previous, next) {
      if (previous == true && next == false && mounted) {
        _loadLocalTimetable();
      }
    });

    ref.listen(homeworkProvider, (_, __) {
      if (_courses.isNotEmpty && _firstWeekMonday != null) {
        _generateAgendaTimeline();
      }
    });

    ref.listen(examProvider, (_, __) {
      if (_firstWeekMonday != null) {
        _generateAgendaTimeline();
      }
    });

    ref.listen(
      settingsProvider.select(
        (s) => (s.timetableAutoSyncEnabled, s.manualFirstWeekMondayIso),
      ),
      (prev, next) {
        if (prev != next && mounted) _loadLocalTimetable();
      },
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          TimetableSubHeader(
            tabController: _tabController,
            hasLocalTimetable: _hasLocalTimetable,
            isLoading: _isLoading,
            onModifyRules: _handleModifyRulesClick,
            onToday: _handleTodayClick,
            onManualRefresh: _handleManualRefresh,
            onShare: _shareTimetable,
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final authState = ref.watch(authStateProvider);

    if (authState.status == AuthStatus.unauthenticated &&
        !authState.hasAccount) {
      return LoginRequiredPlaceholder(
        title: context.l10n.timetableLoginRequiredTitle,
        message: context.l10n.timetableLoginRequiredMessage,
      );
    }

    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_errorMessage != null) return _buildErrorState();
    if (!_hasLocalTimetable) {
      final autoSyncEnabled =
          ref.watch(settingsProvider).timetableAutoSyncEnabled;
      final isSyncing = ref.watch(timetableSyncInProgressProvider);
      return EmptyTimetableState(
        autoSyncEnabled: autoSyncEnabled,
        isSyncing: isSyncing,
      );
    }

    if (_firstWeekMonday == null) return _buildMetadataMissingState();

    final showEndTime =
        ref.watch(settingsProvider.select((s) => s.timetableShowEndTime));

    return TabBarView(
      controller: _tabController,
      children: [
        _KeepAliveWrapper(
          child: TimetableAgendaView(
            agendaTimeline: _agendaTimeline,
            scrollController: _agendaScrollController,
            firstWeekMonday: _firstWeekMonday,
          ),
        ),
        _KeepAliveWrapper(
          child: WeeklyCalendarView(
            key: _weeklyKey,
            courses: _courses,
            firstWeekMonday: _firstWeekMonday!,
            showEndTime: showEndTime,
            onCourseColorChanged: () {
              setState(() {});
            },
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          Text(context.l10n.loadFailed),
          Text(
            _errorMessage!,
            style: TextStyle(color: Theme.of(context).hintColor),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadLocalTimetable,
            child: Text(context.l10n.retry),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataMissingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.info_outline, size: 64, color: Colors.orange),
          const SizedBox(height: 16),
          Text(context.l10n.timetableInfoIncomplete),
          Text(context.l10n.pleaseReDownloadTimetable),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadLocalTimetable,
            child: Text(context.l10n.retry),
          ),
        ],
      ),
    );
  }
}

/// 用于在 TabBarView 中保活子页面状态的包装组件
class _KeepAliveWrapper extends StatefulWidget {
  final Widget child;

  const _KeepAliveWrapper({required this.child});

  @override
  State<_KeepAliveWrapper> createState() => _KeepAliveWrapperState();
}

class _KeepAliveWrapperState extends State<_KeepAliveWrapper>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
