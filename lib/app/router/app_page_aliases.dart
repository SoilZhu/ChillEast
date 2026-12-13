/// 页面别名与中文词汇映射
const Map<String, String> appNavAliases = {
  // 首页
  'homepage': 'home',
  'main': 'home',
  'index': 'home',
  '首页': 'home',
  '主页': 'home',

  // 课表
  'schedule': 'timetable',
  'agenda': 'timetable',
  'course': 'timetable',
  'courses': 'timetable',
  '课表': 'timetable',
  '课程表': 'timetable',
  '查课表': 'timetable',

  // 作业
  'todo': 'homework',
  'todos': 'homework',
  'task': 'homework',
  'tasks': 'homework',
  '作业': 'homework',
  '待办': 'homework',
  '作业待办': 'homework',
  '做作业': 'homework',

  // 通知
  'notices': 'notice',
  'message': 'notice',
  'messages': 'notice',
  'notification': 'notice',
  'notifications': 'notice',
  '通知': 'notice',
  '消息': 'notice',
  '校园通知': 'notice',

  // 功能
  'workspace': 'functions',
  'function': 'functions',
  'tools': 'functions',
  'services': 'functions',
  '功能': 'functions',
  '功能页': 'functions',
  '工作台': 'functions',
  '服务': 'functions',

  // 核心业务
  'grades': 'score',
  'grade': 'score',
  'scores': 'score',
  '成绩': 'score',
  '查成绩': 'score',
  '成绩查询': 'score',

  'exams': 'exam',
  'exam_schedule': 'exam',
  '考试': 'exam',
  '考试安排': 'exam',
  '考试日程': 'exam',

  'classroom': 'empty_classroom',
  'classrooms': 'empty_classroom',
  'empty_classrooms': 'empty_classroom',
  '空教室': 'empty_classroom',
  '空教室查询': 'empty_classroom',
  '自习室': 'empty_classroom',

  'library_home': 'library',
  '图书馆': 'library',
  '图书': 'library',
  '借阅': 'library',
  '图书馆预约': 'library',

  'search_books': 'library_search',
  'book_search': 'library_search',
  'query_books': 'library_search',
  '图书检索': 'library_search',
  '查书': 'library_search',
  '搜索图书': 'library_search',

  'sunshine_service': 'sunshine',
  '阳光服务': 'sunshine',
  '阳光': 'sunshine',
  '诉求反馈': 'sunshine',
  '校长信箱': 'sunshine',

  'sunshine_form': 'sunshine_submit',
  '提交阳光服务': 'sunshine_submit',
  '提交诉求': 'sunshine_submit',
  '反馈诉求': 'sunshine_submit',
  '写信': 'sunshine_submit',

  'questionnaires': 'questionnaire',
  '问卷': 'questionnaire',
  '学工问卷': 'questionnaire',
  '问卷调查': 'questionnaire',

  'leaves': 'leave',
  '请假': 'leave',
  '请假申请': 'leave',
  '请假列表': 'leave',
  '假条': 'leave',

  'leave_form': 'leave_apply',
  '申请请假': 'leave_apply',
  '提交请假': 'leave_apply',
  '请假单': 'leave_apply',

  'repair': 'repairs',
  '报修': 'repairs',
  '报修平台': 'repairs',
  '后勤报修': 'repairs',
  '网络报修': 'repairs',

  '新建报修': 'repair_form',
  '提交报修': 'repair_form',
  '发起报修': 'repair_form',
  '我要报修': 'repair_form',

  'pay_code': 'payment_code',
  '付款码': 'payment_code',
  '校园码': 'payment_code',
  '乘车码': 'payment_code',
  '消费码': 'payment_code',

  'card_recharge': 'recharge',
  'campus_card_recharge': 'recharge',
  '充值': 'recharge',
  '校园卡充值': 'recharge',
  '一卡通充值': 'recharge',

  'ele_recharge': 'electricity_recharge',
  'electricity': 'electricity_recharge',
  '电费': 'electricity_recharge',
  '电费充值': 'electricity_recharge',
  '充电费': 'electricity_recharge',
  '宿舍电费': 'electricity_recharge',

  'hot_water': 'hot_water',
  'hotwater': 'hot_water',
  '热水': 'hot_water',
  '宿舍热水': 'hot_water',
  '开水': 'hot_water',

  'library_reserve_history': 'library_reserve_history',
  '预约历史': 'library_reserve_history',
  '座位预约历史': 'library_reserve_history',

  'transaction_history': 'transactions',
  'card_transactions': 'transactions',
  'bill': 'transactions',
  'bills': 'transactions',
  '校园卡账单': 'transactions',
  '校园卡流水': 'transactions',
  '一卡通账单': 'transactions',
  '流水': 'transactions',
  '消费记录': 'transactions',

  'my_dormitory': 'dormitory',
  '我的宿舍': 'dormitory',
  '宿舍': 'dormitory',
  '寝室': 'dormitory',

  'campus_bus': 'bus',
  '校车': 'bus',
  '实时校车': 'bus',
  '校园巴士': 'bus',

  'bus_route': 'campus_bus_route',
  '校内公交': 'campus_bus_route',
  '校内公交线路': 'campus_bus_route',
  '校车线路': 'campus_bus_route',

  'changsha_bus': 'cs_bus',
  '长沙公交': 'cs_bus',
  '长沙实时公交': 'cs_bus',
  '市公交': 'cs_bus',

  'webvpn': 'vpn',
  'vpn转换': 'vpn',
  'webvpn转换': 'vpn',

  '学工': 'xgxt',
  '学工系统': 'xgxt',

  '办事大厅': 'ehall',
  '一网通办': 'ehall',
  '网上办事大厅': 'ehall',

  '场馆': 'gym',
  '场馆预约': 'gym',
  '体育馆': 'gym',

  '体测': 'physical_test',
  '体测预约': 'physical_test',
  '体质测试': 'physical_test',
  '体测系统': 'physical_test',

  '教评': 'teaching_eval',
  '评教': 'teaching_eval',
  '教评系统': 'teaching_eval',

  '小程序': 'info_portal',
  '更多小程序': 'info_portal',
  '借阅记录': 'borrowing_records',

  '一校通': 'campus_card',
  '校园卡网站': 'campus_card',

  // 设置与个人
  'setting': 'settings',
  '设置': 'settings',
  '设置主页': 'settings',
  '系统设置': 'settings',

  'reminder_settings': 'notification_settings',
  '通知设置': 'notification_settings',
  '提醒设置': 'notification_settings',
  '课程提醒设置': 'notification_settings',

  '课表设置': 'timetable_settings',
  '课表同步设置': 'timetable_settings',

  'theme_settings': 'appearance_settings',
  '外观设置': 'appearance_settings',
  '主题设置': 'appearance_settings',
  '界面设置': 'appearance_settings',

  'language': 'language_settings',
  '语言设置': 'language_settings',
  '多语言设置': 'language_settings',
  '语言': 'language_settings',

  'agent_settings': 'ai_settings',
  'ai设置': 'ai_settings',
  'ai助理设置': 'ai_settings',
  'agent设置': 'ai_settings',
  '助理设置': 'ai_settings',

  'memory_settings': 'ai_memory',
  'ai记忆': 'ai_memory',
  '记忆管理': 'ai_memory',
  'ai记忆管理': 'ai_memory',
  '长期记忆': 'ai_memory',

  'sync_settings': 'data_sync_settings',
  'backup_settings': 'data_sync_settings',
  '数据同步': 'data_sync_settings',
  '数据同步设置': 'data_sync_settings',
  '云同步': 'data_sync_settings',
  '备份设置': 'data_sync_settings',

  'widget': 'widget_settings',
  '小组件设置': 'widget_settings',
  '桌面小组件': 'widget_settings',
  '桌面小组件设置': 'widget_settings',

  'reorder': 'button_reorder',
  '按键排序': 'button_reorder',
  '功能排序': 'button_reorder',
  '快捷按键': 'button_reorder',

  'subscription': 'timetable_subscription',
  '课表订阅': 'timetable_subscription',
  '日历订阅': 'timetable_subscription',
  '课表日历订阅': 'timetable_subscription',

  '关于': 'about',
  '关于我们': 'about',
  '关于自在东湖': 'about',

  'licenses': 'oss_licenses',
  '开源': 'oss_licenses',
  '开源声明': 'oss_licenses',
  '开源协议': 'oss_licenses',

  'terms': 'user_agreement',
  'agreement': 'user_agreement',
  '用户协议': 'user_agreement',
  '服务协议': 'user_agreement',

  'privacy': 'privacy_policy',
  '隐私': 'privacy_policy',
  '隐私政策': 'privacy_policy',
  '隐私协议': 'privacy_policy',

  'feedback': 'help_feedback',
  '帮助': 'help_feedback',
  '反馈': 'help_feedback',
  '帮助与反馈': 'help_feedback',

  'mine': 'profile',
  'user': 'profile',
  '我的': 'profile',
  '个人主页': 'profile',
  '个人中心': 'profile',

  '登录': 'login',
  '重新登录': 'login',
  '切换账号': 'login',
};
