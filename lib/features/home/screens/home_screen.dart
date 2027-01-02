import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../controllers/home_side_effects.dart';
import '../controllers/home_split_navigation.dart';
import '../controllers/home_timetable_loader.dart';
import '../models/home_feed_models.dart';
import '../providers/home_hooks.dart';
import '../utils/feed_sorter.dart';
import '../widgets/home_balance_section.dart';
import '../widgets/home_ehall_order_section.dart';
import '../widgets/home_homework_section.dart';
import '../widgets/home_leave_section.dart';
import '../widgets/home_library_seat_section.dart';
import '../widgets/home_questionnaire_section.dart';
import '../widgets/home_quick_actions_section.dart';
import '../widgets/home_repair_section.dart';
import '../widgets/home_semester_report_banner.dart';
import '../widgets/home_timetable_preview_section.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final Function(int)? onNavigateToTab;

  const HomeScreen({super.key, this.onNavigateToTab});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<HomeCourseItem> _todayCourses = [];
  bool _isLoadingTimetable = false;
  bool _isShowingTomorrow = false;
  DateTime _previewDate = DateTime.now();
  final HomeWidgetSyncThrottler _widgetSyncThrottler =
      HomeWidgetSyncThrottler();
  Widget? _embeddedScreen;
  String? _selectedActionId;
  bool _isTransitioningToRoute = false;

  void _safeNavigate(
    BuildContext context,
    String routePath, {
    Object? extra,
    String? id,
  }) {
    if (canHomeSplitScreen(context)) {
      final builder = ref.read(homeEmbeddedBuilderProvider);
      final embedded = builder?.call(routePath, extra);
      if (embedded != null) {
        setState(() {
          _embeddedScreen = embedded;
          _selectedActionId = id;
        });
        return;
      }
    }

    context.push(routePath, extra: extra);
  }

  @override
  void initState() {
    super.initState();
    _loadPreviewCourses();
    prewarmPaymentCode(ref);
  }

  Future<void> _loadPreviewCourses() async {
    setState(() {
      _isLoadingTimetable = true;
    });

    try {
      final loader = ref.read(homeTimetablePreviewLoaderProvider);
      final result = await HomeTimetableLoader.loadPreviewCourses(loader: loader);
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
    ref.listen(homeTimetableStatusTickProvider, (_, __) {
      if (mounted) {
        _loadPreviewCourses();
      }
    });

    ref.listen(homeHomeworksProvider, (previous, next) {
      next.whenData((list) {
        if (list.isNotEmpty && !_isLoadingTimetable && mounted) {
          _widgetSyncThrottler.syncDebounced();
        }
      });
    });

    final orderedSectionIds = _resolveOrderedSectionIds();
    final builtWidgets = <Widget>[];
    final showSemesterBanner = HomeSemesterReportBanner.hasContent(ref);
    Widget buildSemesterBanner() => HomeSemesterReportBanner(
          onNavigate: (routePath, {extra, id}) =>
              _safeNavigate(context, routePath, extra: extra, id: id),
        );

    var bannerInserted = false;
    var balanceInserted = false;
    for (final sectionId in orderedSectionIds) {
      if (sectionId == 'feed_electricity' ||
          sectionId == 'feed_campus_card' ||
          sectionId == 'feed_balance') {
        if (!balanceInserted && HomeBalanceSection.hasContent(ref)) {
          builtWidgets.add(
            HomeBalanceSection(
              selectedActionId: _selectedActionId,
              onNavigate: (routePath, {extra, id}) =>
                  _safeNavigate(context, routePath, extra: extra, id: id),
            ),
          );
          balanceInserted = true;
        }
        continue;
      }
      final section = _buildFeedSection(sectionId, context);
      if (section != null) {
        builtWidgets.add(section);
      }
      if (showSemesterBanner && !bannerInserted && sectionId == 'feed_quick') {
        builtWidgets.add(buildSemesterBanner());
        bannerInserted = true;
      }
    }
    if (showSemesterBanner && !bannerInserted) {
      builtWidgets.insert(0, buildSemesterBanner());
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
    final appearance = ref.watch(homeAppearanceConfigProvider);
    final manualOrder = appearance.feedOrder;
    if (!appearance.feedAutoSort) {
      return manualOrder;
    }

    final reserves = ref.watch(homeLibraryReservesProvider).valueOrNull ?? [];
    final leaves = ref.watch(homeLeavesProvider).valueOrNull ?? [];
    final exams = ref.watch(homeExamsProvider).valueOrNull ?? [];
    final homeworks = ref.watch(homeHomeworksProvider).valueOrNull ?? [];
    final balance = ref.watch(homeBalanceProvider);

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
      hasBalanceP4: FeedSorter.checkBalanceP4(balance: balance),
    );
  }

  Widget? _buildFeedSection(String sectionId, BuildContext context) {
    void onNavigate(String routePath, {Object? extra, String? id}) =>
        _safeNavigate(context, routePath, extra: extra, id: id);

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
      case 'feed_ehall_order':
        if (!HomeEhallOrderSection.hasContent(ref)) return null;
        return HomeEhallOrderSection(onNavigate: onNavigate);
      case 'feed_electricity':
        if (!HomeElectricitySection.hasContent(ref)) return null;
        return HomeElectricitySection(
          selectedActionId: _selectedActionId,
          onNavigate: onNavigate,
        );
      case 'feed_campus_card':
        if (!HomeCampusCardSection.hasContent(ref)) return null;
        return HomeCampusCardSection(
          selectedActionId: _selectedActionId,
          onNavigate: onNavigate,
        );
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
    widget.onNavigateToTab?.call(index);
  }
}
