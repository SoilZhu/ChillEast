import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import '../services/timetable_service.dart';
import '../services/timetable_storage.dart';
import '../services/timetable_rule_service.dart';
import '../models/course_model.dart';
import '../models/timetable_rule_model.dart';
import '../utils/ics_parser.dart';
import '../utils/date_calculator.dart';
import '../utils/week_parser.dart';
import '../utils/course_color_utils.dart';
import '../providers/timetable_status_provider.dart';
import '../widgets/weekly_calendar_view.dart';
import '../widgets/empty_timetable_state.dart';
import '../widgets/timetable_rule_dialogs.dart';
import '../../homework/providers/homework_provider.dart';
import '../../homework/models/homework_model.dart';
import '../../exam/providers/exam_provider.dart';
import '../../exam/models/exam_schedule_model.dart';
import '../../exam/services/exam_storage.dart';
import '../../workspace/screens/webview_detail_screen.dart';
import '../../../core/state/auth_state.dart';
import '../../profile/providers/settings_provider.dart';
import '../../../core/widgets/login_required_placeholder.dart';
import '../../../core/constants/app_constants.dart';
import 'package:logger/logger.dart';
import '../../../core/utils/l10n_extension.dart';

/// 自定义次顶栏指示器：上圆下方
class MD2Indicator extends Decoration {
  final double indicatorHeight;
  final Color color;
  final double radius;

  const MD2Indicator({
    this.indicatorHeight = 4,
    required this.color,
    this.radius = 4,
  });

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _MD2Painter(this, onChanged);
  }
}

class _MD2Painter extends BoxPainter {
  final MD2Indicator decoration;

  _MD2Painter(this.decoration, VoidCallback? onChanged) : super(onChanged);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    assert(configuration.size != null);

    final rect = Offset(
            offset.dx + 4,
            offset.dy +
                configuration.size!.height -
                decoration.indicatorHeight) &
        Size(configuration.size!.width - 8, decoration.indicatorHeight);

    final paint = Paint()
      ..color = decoration.color
      ..style = PaintingStyle.fill;

    // 上圆下方
    final rrect = RRect.fromLTRBAndCorners(
      rect.left,
      rect.top,
      rect.right,
      rect.bottom,
      topLeft: Radius.circular(decoration.radius),
      topRight: Radius.circular(decoration.radius),
    );

    canvas.drawRRect(rrect, paint);
  }
}

class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({super.key});

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen>
    with SingleTickerProviderStateMixin {
  final Logger _logger = Logger();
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
          // 自愈：有 ICS 但 courses.json 为空时，用 raw 基准 + 本地规则重新生成，
          // 而不是直接展示 ICS 解析的碎片数据（id 随机、课程被拆散）。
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
          // 开学周一按统一优先级解析（元数据/手动设置/猜测），一定有值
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

          // 如果在日程页且数据加载完成，直接跳转
          _scrollToToday();
        } else {
          if (!mounted) return;
          setState(() {
            _hasLocalTimetable = false;
            _isLoading = false;
          });
        }
      } else {
        // 无本地 ICS：规则（尤其是手动加课）仍应生效——以空为基准应用规则
        // 并落盘，然后走正常分支展示。没有规则时才显示空状态。
        List<TimetableRule> rules = [];
        try {
          rules = await _storage.readRules();
        } catch (_) {}
        if (rules.isNotEmpty) {
          try {
            await TimetableRuleService(storage: _storage)
                .applyRulesAndRegenerate();
            // 落盘后已产生 ICS，重新走正常分支（最多递归一次）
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

  /// 生成完整的日程时间轴（跨周）
  void _generateAgendaTimeline() {
    if (_firstWeekMonday == null) return;

    final Map<DateTime, List<CourseModel>> grouped = {};

    // 遍历 1 到 25 周（通常学期长度）
    for (int w = 1; w <= 25; w++) {
      for (int d = 1; d <= 7; d++) {
        final date = DateCalculator.calculateDate(
          firstWeekMonday: _firstWeekMonday!,
          weekNumber: w,
          dayOfWeek: d,
        );
        // 清除时间，只保留年月日用于比较
        final dayKey = DateTime(date.year, date.month, date.day);

        // 查找属于这周这一天的课程
        final dayCourses = _courses.where((c) {
          if (c.dayOfWeek != d) return false;
          final weeks = WeekParser.parseWeeks(c.weeks);
          return weeks.contains(w);
        }).toList();

        // 查找属于这天的作业
        final homeworkState = ref.read(homeworkProvider);
        final hasHomework = homeworkState.maybeWhen(
          data: (list) => list.any((h) =>
              h.status == HomeworkStatus.pending &&
              h.endTime != null &&
              h.endTime?.year == dayKey.year &&
              h.endTime?.month == dayKey.month &&
              h.endTime?.day == dayKey.day),
          orElse: () => false,
        );

        // 查找属于这天的考试（只取本学期的考试）
        final examState = ref.read(examProvider);
        final hasExam = examState.maybeWhen(
          data: (list) => list.any((e) =>
              e.isCurrentSemester(firstWeekMonday: _firstWeekMonday) &&
              e.time != null &&
              e.time!.year == dayKey.year &&
              e.time!.month == dayKey.month &&
              e.time!.day == dayKey.day),
          orElse: () => false,
        );

        if (dayCourses.isNotEmpty || hasHomework || hasExam) {
          dayCourses.sort((a, b) => a.startPeriod.compareTo(b.startPeriod));
          grouped[dayKey] = dayCourses;
        }
      }
    }

    // 补充可能处于开学前夕（如开学补考）的本学期考试日期
    final examList = ref.read(examProvider).maybeWhen(
          data: (list) => list,
          orElse: () => <ExamScheduleModel>[],
        );
    for (final e in examList) {
      if (ExamStorage.isManualExamExpired(e)) continue;
      if (!e.isCurrentSemester(firstWeekMonday: _firstWeekMonday)) continue;
      if (e.time == null) continue;
      final dayKey = DateTime(e.time!.year, e.time!.month, e.time!.day);
      if (!grouped.containsKey(dayKey)) {
        grouped[dayKey] = [];
      }
    }

    final sortedEntries = grouped.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    // 找到离今天最近的
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    int closestIndex = -1;

    for (int i = 0; i < sortedEntries.length; i++) {
      if (!sortedEntries[i].key.isBefore(today)) {
        closestIndex = i;
        break;
      }
    }

    setState(() {
      _agendaTimeline = sortedEntries;
      _todayIndex = closestIndex;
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

    // 立即尝试跳转（如果已经有 clients）
    if (_agendaScrollController.hasClients) {
      _performScroll(animate: animate);
    }

    // 保底：在下一帧再次尝试（确保内容已渲染）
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

    double offset = 0;
    for (int i = 0; i < _todayIndex && i < _agendaTimeline.length; i++) {
      // 月份标题高度 (40px)
      if (i == 0 ||
          _agendaTimeline[i].key.month != _agendaTimeline[i - 1].key.month) {
        offset += 40.0;
      }
      final date = _agendaTimeline[i].key;
      final courseCount = _agendaTimeline[i].value.length;
      final examCount = examList
          .where((e) =>
              !ExamStorage.isManualExamExpired(e) &&
              e.isCurrentSemester(firstWeekMonday: _firstWeekMonday) &&
              e.time != null &&
              e.time!.year == date.year &&
              e.time!.month == date.month &&
              e.time!.day == date.day)
          .length;
      final homeworkCount = homeworkList
          .where((h) =>
              h.status == HomeworkStatus.pending &&
              h.endTime != null &&
              h.endTime?.year == date.year &&
              h.endTime?.month == date.month &&
              h.endTime?.day == date.day)
          .length;

      // 精确卡片高度：课程卡片 64px (60+4), 考试卡片 65px (61+4), 作业卡片 61px (57+4)
      final rightContentHeight =
          courseCount * 64.0 + examCount * 65.0 + homeworkCount * 61.0;
      // 左侧日期栏固定高度 56px (Text 16px + SizedBox 4px + Circle 36px)
      final rowHeight = rightContentHeight > 56.0 ? rightContentHeight : 56.0;
      // 区域底部外边距 24px
      final sectionHeight = rowHeight + 24.0;
      offset += sectionHeight;
    }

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
    setState(() {
      _isLoading = true;
    });
    try {
      final service = TimetableService();
      await service.downloadAndSaveTimetable(
          semester: AppConstants.defaultSemester,
          onProgress: (status) {
            // 如果需要，可以在这里显示一个小气泡或提示
          });

      // 重新加载本地数据
      await _loadLocalTimetable();

      // 刷新考试日程
      ref.read(examProvider.notifier).refresh();

      // 刷新全局状态
      ref.read(timetableStatusProvider.notifier).refresh();

      // 重新安排通知
      final l10n = context.l10n;
      await ref.read(settingsProvider.notifier).rescheduleNotifications();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(l10n.timetableRefreshed), behavior: SnackBarBehavior.floating),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.timetableRefreshFailed(e.toString())), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted)
        setState(() {
          _isLoading = false;
        });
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
    try {
      // 确保分享出去的 ICS 已经完整应用所有调课、停课及自定义规则
      try {
        await TimetableRuleService().applyRulesAndRegenerate();
      } catch (e) {
        _logger.w('Regenerating rules before sharing failed: $e');
      }

      final filePath = await _storage.getTimetableFilePath();
      if (filePath == null) {
        throw Exception(l10n.timetableFileNotFound);
      }

      // 使用 share_plus 分享文件
      await Share.shareXFiles(
        [XFile(filePath)],
        text: l10n.shareTimetableText,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.shareFailed(e.toString()))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 监听全局课表状态刷新（云备份恢复/后台同步完成），立即重载本地课表
    ref.listen(timetableStatusProvider, (_, __) {
      if (mounted) {
        _loadLocalTimetable();
      }
    });

    // 监听静默同步进程（完成时重新拉取最新课表，确保退出转圈状态）
    ref.listen(timetableSyncInProgressProvider, (previous, next) {
      if (previous == true && next == false && mounted) {
        _loadLocalTimetable();
      }
    });

    // 监听作业变化，同步刷新日程轴
    ref.listen(homeworkProvider, (_, __) {
      if (_courses.isNotEmpty && _firstWeekMonday != null) {
        _generateAgendaTimeline();
      }
    });

    // 监听考试变化，同步刷新日程轴
    ref.listen(examProvider, (_, __) {
      if (_firstWeekMonday != null) {
        _generateAgendaTimeline();
      }
    });

    // 自动同步开关/手动周一变化（关闭会删本地课表 / 开启会立即同步 /
    // 手动周一改变排期基准）时重载本地数据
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
          _buildSubHeader(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildSubHeader() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
      ),
      child: Row(
        children: [
          Expanded(
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: EdgeInsets.zero,
              labelPadding: const EdgeInsets.symmetric(horizontal: 20),
              labelColor: Theme.of(context).primaryColor,
              unselectedLabelColor:
                  Theme.of(context).brightness == Brightness.dark
                      ? Colors.white60
                      : Colors.grey[600],
              labelStyle:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              unselectedLabelStyle:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
              indicatorSize: TabBarIndicatorSize.label,
              dividerColor: Colors.transparent,
              indicator: MD2Indicator(
                color: Theme.of(context).primaryColor,
                indicatorHeight: 4,
                radius: 4,
              ),
              tabs: [
                Tab(text: context.l10n.tabAgenda),
                Tab(text: context.l10n.tabWeek),
              ],
            ),
          ),
          // 💡 右侧操作按钮（调整/刷新常驻：无本地课表时也能加课或手动同步）
          IconButton(
            icon: Icon(Icons.tune_rounded,
                size: 22,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white70
                    : const Color(0xFF5F6368)),
            onPressed: _handleModifyRulesClick,
            tooltip: context.l10n.adjustTimetable,
          ),
          if (_hasLocalTimetable) ...[
            IconButton(
              icon: Icon(Icons.today_rounded,
                  size: 22,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white70
                      : const Color(0xFF5F6368)),
              onPressed: _handleTodayClick,
              tooltip: context.l10n.backToToday,
            ),
          ],
          IconButton(
            icon: Icon(Icons.download_rounded,
                size: 22,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white70
                    : const Color(0xFF5F6368)),
            onPressed: _isLoading ? null : _handleManualRefresh,
            tooltip: context.l10n.refreshTimetable,
          ),
          if (_hasLocalTimetable) ...[
            IconButton(
              icon: Icon(Icons.share_rounded,
                  size: 20,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white70
                      : const Color(0xFF5F6368)),
              onPressed: _shareTimetable,
              tooltip: context.l10n.shareTimetable,
            ),
          ],
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final authState = ref.watch(authStateProvider);

    // 只有在完全没有本地账号信息时，才显示登录占位符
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

    // 如果没有课程但是有元数据（已同步过），则继续渲染（为了展示作业）
    if (_firstWeekMonday == null) return _buildMetadataMissingState();

    final showEndTime =
        ref.watch(settingsProvider.select((s) => s.timetableShowEndTime));

    return TabBarView(
      controller: _tabController,
      children: [
        _KeepAliveWrapper(child: _buildAgendaView()),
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

  Widget _buildAgendaView() {
    if (_agendaTimeline.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy_rounded,
                size: 48, color: Theme.of(context).hintColor.withValues(alpha: 0.3)),
            const SizedBox(height: 16),
            Text(context.l10n.noCoursesThisSemester,
                style: TextStyle(color: Theme.of(context).hintColor)),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _agendaScrollController,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _agendaTimeline.length,
      itemBuilder: (context, index) {
        final entry = _agendaTimeline[index];
        final bool showMonth = index == 0 ||
            entry.key.month != _agendaTimeline[index - 1].key.month;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showMonth) _buildMonthHeader(entry.key.month),
            _buildAgendaDaySection(entry.key, entry.value),
          ],
        );
      },
    );
  }

  Widget _buildMonthHeader(int month) {
    final months = [
      context.l10n.month1,
      context.l10n.month2,
      context.l10n.month3,
      context.l10n.month4,
      context.l10n.month5,
      context.l10n.month6,
      context.l10n.month7,
      context.l10n.month8,
      context.l10n.month9,
      context.l10n.month10,
      context.l10n.month11,
      context.l10n.month12,
    ];
    return Container(
      height: 40,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.only(
          top: 0, left: 62, bottom: 12), // 顶部压缩实现字体上移，底部维持 12px 间距
      child: Text(
        months[month - 1],
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : const Color(0xFF202124),
          height: 1.0, // 紧凑行高进一步上移
        ),
      ),
    );
  }

  Widget _buildAgendaDaySection(DateTime date, List<CourseModel> courses) {
    final weekDays = [
      context.l10n.weekdayMon,
      context.l10n.weekdayTue,
      context.l10n.weekdayWed,
      context.l10n.weekdayThu,
      context.l10n.weekdayFri,
      context.l10n.weekdaySat,
      context.l10n.weekdaySun,
    ];
    final dayName = weekDays[date.weekday - 1];
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 左侧日期栏
          SizedBox(
            width: 50,
            child: Column(
              children: [
                Text(dayName,
                    style: TextStyle(
                      color: isToday
                          ? Theme.of(context).primaryColor
                          : (Theme.of(context).brightness == Brightness.dark
                              ? Colors.white70
                              : Colors.grey[600]),
                      fontSize: 13,
                      fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                    )),
                const SizedBox(height: 4),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isToday
                        ? Theme.of(context).primaryColor
                        : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${date.day}',
                    style: TextStyle(
                      color: isToday
                          ? Colors.white
                          : Theme.of(context).textTheme.bodyLarge?.color,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // 右侧课程卡片列表
          Expanded(
            child: Column(
              children: [
                ..._buildDayExamItems(date),
                ..._buildDayHomeworkItems(date),
                ...courses
                    .map((course) => _buildCourseAgendaCard(course))
                    .toList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCourseAgendaCard(CourseModel course) {
    final baseColor = CourseColorUtils.getColorForCourse(course.name);

    final startTime =
        DateCalculator.getSectionTime(course.startPeriod)['start']!;
    final endTime = DateCalculator.getSectionTime(course.endPeriod)['end']!;
    final timeRange =
        '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}-'
        '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      height: 60,
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            course.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            [timeRange, course.classroom.trim(), course.teacher.trim()]
                .where((s) => s.isNotEmpty)
                .join(', '),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Icon(Icons.error_outline, size: 64, color: Colors.red),
      const SizedBox(height: 16),
      Text(context.l10n.loadFailed),
      Text(_errorMessage!,
          style: TextStyle(color: Theme.of(context).hintColor),
          textAlign: TextAlign.center),
      const SizedBox(height: 24),
      ElevatedButton(onPressed: _loadLocalTimetable, child: Text(context.l10n.retry)),
    ]));
  }

  Widget _buildMetadataMissingState() {
    return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Icon(Icons.info_outline, size: 64, color: Colors.orange),
      const SizedBox(height: 16),
      Text(context.l10n.timetableInfoIncomplete),
      Text(context.l10n.pleaseReDownloadTimetable),
      const SizedBox(height: 24),
      ElevatedButton(onPressed: _loadLocalTimetable, child: Text(context.l10n.retry)),
    ]));
  }

  List<Widget> _buildDayExamItems(DateTime date) {
    final examState = ref.watch(examProvider);
    return examState.maybeWhen(
      data: (list) {
        final dayExams = list
            .where((e) =>
                !ExamStorage.isManualExamExpired(e) &&
                e.isCurrentSemester(firstWeekMonday: _firstWeekMonday) &&
                e.time != null &&
                e.time!.year == date.year &&
                e.time!.month == date.month &&
                e.time!.day == date.day)
            .toList();

        // 按时间升序排列
        dayExams.sort(ExamScheduleModel.compareTime);

        return dayExams.map((e) => _buildExamAgendaTask(e)).toList();
      },
      orElse: () => [],
    );
  }

  Widget _buildExamAgendaTask(ExamScheduleModel item) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final timeStr = item.time != null ? DateFormat('HH:mm').format(item.time!) : '';
    final location = item.location?.trim() ?? '';
    final timeLocation = location.isNotEmpty ? '$timeStr @ $location' : timeStr;

    final title = item.title.trim();
    final course = item.courseName.trim();
    final displayTitle = course.isNotEmpty
        ? (title.isNotEmpty && title != course ? '$course · $title' : course)
        : title;

    final showStatus = item.status.isNotEmpty &&
        item.status != '待考' &&
        item.status != context.l10n.examStatusPending;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (item.detailUrl.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => WebViewDetailScreen(
                url: item.detailUrl,
                title: item.title,
              ),
            ),
          );
        }
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF382326) : const Color(0xFFFFEBEE),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: const Color(0xFFE53935).withValues(alpha: isDark ? 0.3 : 0.2),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.quiz_outlined,
              size: 22,
              color: Color(0xFFE53935),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          displayTitle,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF2D3436),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (showStatus) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE53935).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.status,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE53935),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timeLocation,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? Colors.white70
                          : const Color(0xFF7F8C8D),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDayHomeworkItems(DateTime date) {
    final homeworkState = ref.watch(homeworkProvider);
    return homeworkState.maybeWhen(
      data: (list) {
        final dayHomework = list
            .where((h) =>
                h.status == HomeworkStatus.pending &&
                h.endTime != null && // 👈 只显示有截止时间的作业
                h.endTime?.year == date.year &&
                h.endTime?.month == date.month &&
                h.endTime?.day == date.day)
            .toList();

        // 按截止时间升序排列 (时间小的排前面)
        dayHomework.sort((a, b) => a.endTime!.compareTo(b.endTime!));

        return dayHomework.map((h) => _buildHomeworkAgendaTask(h)).toList();
      },
      orElse: () => [],
    );
  }

  Widget _buildHomeworkAgendaTask(HomeworkModel item) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF3D3D29)
            : const Color(0xFFFFF9E6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          const Icon(Icons.assignment_late_outlined,
              size: 18, color: Color(0xFFF39C12)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : const Color(0xFF2D3436),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${item.courseName} · ${context.l10n.deadlinePrefix} ${item.endTime != null ? DateFormat('HH:mm').format(item.endTime!) : context.l10n.noDeadline}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white70
                        : const Color(0xFF7F8C8D),
                  ),
                ),
              ],
            ),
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

