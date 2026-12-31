import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/ai/providers/ai_memory_provider.dart';
import '../../core/ai/services/ai_attachment_store.dart';
import '../../core/mcp/services/mcp_tool_registry_core.dart';
import '../../core/mcp/tools/attachment_tool.dart';
import '../../core/mcp/tools/memory_tool.dart';
import '../../core/mcp/tools/open_page_tool.dart';
import '../../core/mcp/tools/settings_tool.dart';
import 'tools/campus_bus_tool.dart';
import 'tools/campus_card_tool.dart';
import 'tools/campus_notice_tool.dart';
import 'tools/classroom_tool.dart';
import 'tools/course_reminder_tool.dart';
import 'tools/dormitory_tool.dart';
import 'tools/electricity_tool.dart';
import 'tools/exam_tool.dart';
import 'tools/homework_tools.dart';
import 'tools/hot_water_tool.dart';
import 'tools/layout_tool.dart';
import 'tools/leave_tool.dart';
import 'tools/library_tool.dart';
import 'tools/notice_tool.dart';
import 'tools/personal_info_tool.dart';
import 'tools/questionnaire_tool.dart';
import 'tools/repair_tool.dart';
import 'tools/score_tool.dart';
import 'tools/sunshine_tool.dart';
import 'tools/sync_tool.dart';
import 'tools/timetable_rule_tool.dart';
import 'tools/timetable_tool.dart';
import 'tools/transaction_tool.dart';
import '../../core/services/app_settings_service.dart';
import '../../core/utils/secure_storage_helper.dart';
import '../../features/campus_bus/providers/campus_bus_provider.dart';
import '../../features/campus_notice/services/campus_notice_service.dart';
import '../../features/dormitory/services/dormitory_service.dart';
import '../../features/exam/providers/exam_provider.dart';
import '../../features/homework/providers/homework_provider.dart';
import '../../features/leave/services/leave_service.dart';
import '../../features/library/providers/library_provider.dart';
import '../../features/notice/services/notice_service.dart';
import '../../features/profile/providers/personal_info_provider.dart';
import '../../features/questionnaire/services/questionnaire_service.dart';
import '../../features/repairs/services/repair_service.dart';
import '../../features/score/services/score_service.dart';
import '../../features/sunshine/services/sunshine_service.dart';
import '../../features/timetable/providers/timetable_settings_provider.dart';
import '../../features/timetable/providers/timetable_status_provider.dart';
import '../../features/timetable/services/timetable_rule_service.dart';
import '../../features/timetable/services/timetable_service.dart';
import '../../features/workspace/services/campus_card_service.dart';
import '../../features/workspace/services/classroom_service.dart';
import '../../features/workspace/services/electricity_service.dart';
import '../../features/workspace/services/hot_water_service.dart';
import '../../features/workspace/services/transaction_service.dart';

/// Builds and populates the application's [McpToolRegistry] with all
/// feature-backed tools. Wired via `ProviderScope(overrides: ...)` in `main.dart`.
McpToolRegistry buildAppMcpToolRegistry(Ref ref) {
  final electricityService = ref.watch(electricityServiceProvider);
  final campusCardService = ref.watch(campusCardServiceProvider);
  final libraryService = ref.watch(libraryServiceProvider);
  final libraryBookService = ref.watch(libraryBookServiceProvider);
  final sunshineService = ref.watch(sunshineServiceProvider);
  final questionnaireService = ref.watch(questionnaireServiceProvider);
  final leaveService = ref.watch(leaveServiceProvider);
  final transactionService = ref.watch(transactionServiceProvider);
  final repairService = ref.watch(repairServiceProvider);
  final homeworkStorage = ref.watch(homeworkStorageProvider);
  final examStorage = ref.watch(examStorageProvider);
  final examService = ref.watch(examServiceProvider);
  final memoryStorage = ref.watch(aiMemoryStorageProvider);
  final timetableService = ref.watch(timetableServiceProvider);
  final timetableRuleService = ref.watch(timetableRuleServiceProvider);
  final homeworkService = ref.watch(homeworkServiceProvider);
  final secureStorage = ref.watch(secureStorageHelperProvider);
  final classroomService = ref.watch(classroomServiceProvider);
  final scoreService = ref.watch(scoreServiceProvider);
  final noticeService = ref.watch(noticeServiceProvider);
  final campusNoticeService = ref.watch(campusNoticeServiceProvider);
  final profileCachedReader = ref.watch(studentProfileCachedReaderProvider);
  final profileCacheWriter = ref.watch(studentProfileCacheWriterProvider);
  final profileFetcher = ref.watch(studentProfileFetcherProvider);
  final attachmentStore = ref.watch(aiAttachmentStoreProvider);
  final campusBusGateway = ref.watch(campusBusGatewayProvider);
  final dormitoryService = ref.watch(dormitoryServiceProvider);
  final hotWaterService = ref.watch(hotWaterServiceProvider);
  final settingsService = ref.watch(appSettingsServiceProvider);

  final registry = McpToolRegistry();

  Future<void> reloadHomework() async {
    try {
      await ref.read(homeworkProvider.notifier).reloadFromStorage();
    } catch (_) {}
  }

  Future<void> reloadExams() async {
    try {
      await ref.read(examProvider.notifier).reloadFromStorage();
    } catch (_) {}
  }

  Future<void> reloadMemories() async {
    try {
      await ref.read(aiMemoryProvider.notifier).reloadFromStorage();
    } catch (_) {}
  }

  Future<void> reloadTimetable() async {
    try {
      await ref.read(timetableStatusProvider.notifier).refresh();
      await ref.read(timetableRescheduleNotificationsProvider)?.call();
    } catch (_) {}
  }

  // 注册标准 MCP 工具
  // 1. 课表查询
  registry.register(TimetableTool.create(service: timetableService));

  // 1.1 课表规则管理（调休、停课、手动添加课程、删除规则）
  registry.register(TimetableRuleTool.create(
    service: timetableRuleService,
    onChanged: reloadTimetable,
  ));

  // 1.2 课程个性化提醒管理（提前/延后/准时/关闭，按周/单次/全学期生效）
  registry.register(CourseReminderTool.create(ref: ref));

  // 2. 作业查询
  registry.register(HomeworkQueryTool.create(
    storage: homeworkStorage,
    service: homeworkService,
    secureStorage: secureStorage,
  ));

  // 3. 作业添加（写文件后刷新 homeworkProvider，否则作业页看不到）
  registry.register(
    HomeworkAddTool.create(
      storage: homeworkStorage,
      onChanged: reloadHomework,
    ),
  );

  // 4. 作业完成（仅限手动添加）
  registry.register(
    HomeworkCompleteTool.create(
      storage: homeworkStorage,
      onChanged: reloadHomework,
    ),
  );

  // 5. 空教室查询
  registry.register(ClassroomTool.create(service: classroomService));

  // 6. 成绩查询
  registry.register(ScoreTool.create(service: scoreService));

  // 7. 校园卡余额查询
  registry.register(CampusCardTool.create(service: campusCardService));

  // 8. 电费充值与查询 (query_electricity 作为不进入 tools/list 的兼容别名)
  registry.register(ElectricityTool.create(service: electricityService));
  registry.registerAlias('query_electricity', 'recharge_electricity');

  // 9. 通知查询
  registry.register(NoticeTool.create(service: noticeService));

  // 10. 图书馆上次座位查询
  registry.register(LibraryLastSeatQueryTool.create(service: libraryService));

  // 11. 图书馆座位预约（支持默认上次座位与强制确认）
  registry.register(LibraryReserveTool.create(service: libraryService));

  // 11.0 图书馆快速预约 (quick_reserve 为不进入 tools/list 的兼容别名)
  registry.register(LibraryQuickReserveTool.create(service: libraryService));
  registry.registerAlias('quick_reserve', 'quick_reserve_library_seat');

  // 11.1 图书馆图书检索 (query_books 为不进入 tools/list 的兼容别名)
  registry.register(LibraryBookSearchTool.create(service: libraryBookService));
  registry.registerAlias('query_books', 'search_library_books');

  // 11.2 图书馆图书详情与馆藏查询 (query_book_detail 为兼容别名)
  registry.register(LibraryBookDetailTool.create(service: libraryBookService));
  registry.registerAlias('query_book_detail', 'query_library_book_detail');

  // 12. 阳光服务受理部门查询
  registry
      .register(SunshineDepartmentsQueryTool.create(service: sunshineService));

  // 13. 阳光服务诉求快速提交
  registry.register(SunshineSubmitTool.create(service: sunshineService));

  // 14. 学工问卷列表查询
  registry
      .register(QuestionnaireListTool.create(service: questionnaireService));

  // 15. 学工问卷题目查询
  registry
      .register(QuestionnaireDetailTool.create(service: questionnaireService));

  // 16. 学工问卷代填提交（需用户确认）
  registry
      .register(QuestionnaireSubmitTool.create(service: questionnaireService));

  // 17. 请假记录查询
  registry.register(LeaveListTool.create(service: leaveService));

  // 18. 请假单详情查询
  registry.register(LeaveDetailTool.create(service: leaveService));

  // 19. 请假代提交（需用户确认）
  registry.register(LeaveSubmitTool.create(service: leaveService));

  // 20. 校园卡账单查询 (query_bill 为兼容别名)
  registry.register(TransactionTool.create(service: transactionService));
  registry.registerAlias('query_bill', 'query_card_transactions');

  // 21. 报修工单查询 (query_repair_orders 为兼容别名)
  registry.register(RepairOrdersQueryTool.create(service: repairService));
  registry.registerAlias('query_repair_orders', 'query_repairs');

  // 22. 报修工单详情查询
  registry.register(RepairDetailTool.create(service: repairService));

  // 23. 报修工单提交（后勤报修必带图，需用户确认）
  registry.register(RepairSubmitTool.create(service: repairService));

  // 24. 报修工单取消（需用户确认）
  registry.register(RepairCancelTool.create(service: repairService));

  // 25. 考试日程与安排查询 (query_exam_schedule 为兼容别名)
  registry.register(
      ExamQueryTool.create(storage: examStorage, service: examService));
  registry.registerAlias('query_exam_schedule', 'query_exams');

  // 26. 考试日程手动添加 (add_exam_schedule 为兼容别名)
  registry.register(
      ExamAddTool.create(storage: examStorage, onChanged: reloadExams));
  registry.registerAlias('add_exam_schedule', 'add_exam');

  // 27. 记忆沉淀与管理 (save_memory 为兼容别名)
  registry.register(
      MemoryAddTool.create(storage: memoryStorage, onChanged: reloadMemories));
  registry.registerAlias('save_memory', 'add_memory');

  // 28. 记忆查询 (query_memories)
  registry.register(MemoryQueryTool.create(storage: memoryStorage));

  // 29. 记忆删除 (delete_memory)
  registry.register(MemoryDeleteTool.create(
      storage: memoryStorage, onChanged: reloadMemories));

  // 30. 打开具体页面与切换 Tab (navigate_to_page / open_screen 为兼容别名)
  registry.register(OpenPageTool.create());
  registry.registerAlias('navigate_to_page', 'open_page');
  registry.registerAlias('open_screen', 'open_page');

  // 31. 应用设置查询与修改 (configure_settings / query_settings 为兼容别名)
  registry.register(SettingsTool.create(service: settingsService));
  registry.registerAlias('configure_settings', 'manage_settings');
  registry.registerAlias('query_settings', 'manage_settings');

  // 31.1 界面布局、功能入口与桌面小组件显隐/排序
  registry.register(LayoutTool.create(ref: ref));

  // 31.2 手动同步数据（云端备份 / 课表刷新）
  registry.register(SyncTool.create(ref: ref));

  // 32. 校园官网公告与学术活动查询
  registry.register(CampusNoticeTool.create(service: campusNoticeService));

  // 33. 校车实时追踪与站点查询
  registry.register(CampusBusTool.create(gateway: campusBusGateway));

  // 34. 宿舍信息查询
  registry.register(DormitoryTool.create(service: dormitoryService));

  // 35. 宿舍热水记录查询与阀门控制
  registry.register(HotWaterTool.create(service: hotWaterService));

  // 36. 借教室规则、审核人、记录查询与申请/撤销
  registry.register(ClassroomBorrowInfoTool.create(service: classroomService));
  registry
      .register(ClassroomBorrowSubmitTool.create(service: classroomService));
  registry
      .register(ClassroomBorrowRevokeTool.create(service: classroomService));

  // 37. 个人信息查询（学号、姓名、学院、专业、班级、年级等）
  registry.register(PersonalInfoTool.create(
    readCached: profileCachedReader,
    fetchRemote: profileFetcher,
    writeCached: profileCacheWriter,
  ));

  // 38. 会话文档附件（docx / xlsx）按需读取与检索
  registry.register(AttachmentListTool.create(store: attachmentStore));
  registry.register(AttachmentReadTool.create(store: attachmentStore));
  registry.register(AttachmentSearchTool.create(store: attachmentStore));

  return registry;
}
