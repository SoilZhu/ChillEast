import 'app_nav_page_info.dart';

/// 应用内置页面清单
const Map<String, AppNavPageInfo> appNavPages = {
  // 底部 Tab
  'home': AppNavPageInfo(
    id: 'home',
    title: '首页',
    description: '应用首页与快速功能入口',
    isTab: true,
    tabIndex: 0,
  ),
  'timetable': AppNavPageInfo(
    id: 'timetable',
    title: '课表',
    description: '个人课表与日程总览',
    isTab: true,
    tabIndex: 1,
  ),
  'homework': AppNavPageInfo(
    id: 'homework',
    title: '作业待办',
    description: '作业列表与个人待办事项',
    isTab: true,
    tabIndex: 2,
  ),
  'notice': AppNavPageInfo(
    id: 'notice',
    title: '校园通知',
    description: '学校通知公告与消息列表',
    isTab: true,
    tabIndex: 3,
  ),
  'functions': AppNavPageInfo(
    id: 'functions',
    title: '功能页',
    description: '全部校园功能与服务工作台',
    isTab: true,
    tabIndex: 4,
  ),

  // 核心业务功能
  'score': AppNavPageInfo(
    id: 'score',
    title: '成绩查询',
    description: '学期成绩与学分绩点查询',
  ),
  'exam': AppNavPageInfo(
    id: 'exam',
    title: '考试安排',
    description: '期末/期中考试日程、考场与座位查询',
  ),
  'empty_classroom': AppNavPageInfo(
    id: 'empty_classroom',
    title: '空教室查询',
    description: '各教学楼空闲教室与自习教室查询',
  ),
  'library': AppNavPageInfo(
    id: 'library',
    title: '图书馆',
    description: '图书馆主页与座位预约',
  ),
  'library_search': AppNavPageInfo(
    id: 'library_search',
    title: '图书检索',
    description: '馆藏图书检索与借阅详情查询',
  ),
  'sunshine': AppNavPageInfo(
    id: 'sunshine',
    title: '阳光服务',
    description: '阳光服务诉求反馈与回复进度查看',
  ),
  'sunshine_submit': AppNavPageInfo(
    id: 'sunshine_submit',
    title: '提交阳光服务',
    description: '向学校提交阳光服务信访与诉求',
  ),
  'questionnaire': AppNavPageInfo(
    id: 'questionnaire',
    title: '学工问卷',
    description: '学工系统各类问卷调查与假期去向统计',
  ),
  'leave': AppNavPageInfo(
    id: 'leave',
    title: '请假申请',
    description: '学工请假记录与审批进度',
  ),
  'leave_apply': AppNavPageInfo(
    id: 'leave_apply',
    title: '提交请假',
    description: '在线填写提交新的请假申请单',
  ),
  'repairs': AppNavPageInfo(
    id: 'repairs',
    title: '报修平台',
    description: '校园设施与后勤网络报修工单列表',
  ),
  'repair_form': AppNavPageInfo(
    id: 'repair_form',
    title: '提交报修',
    description: '在线发起新的后勤或网络报修单',
  ),
  'payment_code': AppNavPageInfo(
    id: 'payment_code',
    title: '校园卡付款码',
    description: '一卡通食堂消费与商户付款码',
  ),
  'recharge': AppNavPageInfo(
    id: 'recharge',
    title: '校园卡充值',
    description: '一卡通余额微信/支付宝在线充值',
  ),
  'electricity_recharge': AppNavPageInfo(
    id: 'electricity_recharge',
    title: '电费充值',
    description: '学生宿舍电费查询与购电充值',
  ),
  'hot_water': AppNavPageInfo(
    id: 'hot_water',
    title: '宿舍热水',
    description: '宿舍热水开阀控制与消费记录查询',
  ),
  'transactions': AppNavPageInfo(
    id: 'transactions',
    title: '校园卡账单流水',
    description: '校园一卡通近期消费流水与历史账单',
  ),
  'dormitory': AppNavPageInfo(
    id: 'dormitory',
    title: '我的宿舍',
    description: '学生宿舍楼栋、房号与床位信息',
  ),
  'semester_report': AppNavPageInfo(
    id: 'semester_report',
    title: '学期回顾',
    description: '第14周起开放的学期生活回顾与长截图生成',
  ),
  'bus': AppNavPageInfo(
    id: 'bus',
    title: '实时校车',
    description: '校园巴士实时位置与发车班次追踪',
  ),
  'campus_bus_route': AppNavPageInfo(
    id: 'campus_bus_route',
    title: '校内公交线路',
    description: '校内公交线路图与停靠站点',
  ),
  'campus_notice': AppNavPageInfo(
    id: 'campus_notice',
    title: '公告与活动',
    description: '湖南农业大学各学院与部门通知公告及学术活动聚合',
  ),
  'cs_bus': AppNavPageInfo(
    id: 'cs_bus',
    title: '长沙实时公交',
    description: '长沙市区公共交通与公交车实时到站',
  ),
  'vpn': AppNavPageInfo(
    id: 'vpn',
    title: 'WebVPN 转换',
    description: '校外内网资源 WebVPN 链接转换器',
  ),
  'jwxt': AppNavPageInfo(
    id: 'jwxt',
    title: '教务系统',
    description: '强智教务学期理论课表、课表查询、调课查询与培养方案',
  ),
  'email_apply': AppNavPageInfo(
    id: 'email_apply',
    title: '邮箱申请',
    description: '办事大厅校园电子邮箱申请',
  ),
  'deepseek': AppNavPageInfo(
    id: 'deepseek',
    title: '湘农 LLM',
    description: '湖南农业大学校园 LLM AI 对话助手',
  ),
  'xgxt': AppNavPageInfo(
    id: 'xgxt',
    title: '学工系统',
    description: '湖南农大学工系统移动端',
  ),
  'ehall': AppNavPageInfo(
    id: 'ehall',
    title: '办事大厅',
    description: '学校网上综合办事大厅',
  ),
  'ehall_orders': AppNavPageInfo(
    id: 'ehall_orders',
    title: '我的办件',
    description: '办事大厅进行中、已完成和草稿办件',
  ),
  'gym': AppNavPageInfo(
    id: 'gym',
    title: '场馆预约',
    description: '校园体育场馆与运动场地预约',
  ),
  'physical_test': AppNavPageInfo(
    id: 'physical_test',
    title: '体测预约',
    description: '学生体质健康测试预约系统',
  ),
  'teaching_eval': AppNavPageInfo(
    id: 'teaching_eval',
    title: '教评系统',
    description: '学期教师教学质量评价系统',
  ),
  'info_portal': AppNavPageInfo(
    id: 'info_portal',
    title: '更多小程序',
    description: '校园综合应用与微服务集合',
  ),
  'borrowing_records': AppNavPageInfo(
    id: 'borrowing_records',
    title: '借阅记录',
    description: '图书馆个人借阅记录与状态查询',
  ),
  'library_reserve_history': AppNavPageInfo(
    id: 'library_reserve_history',
    title: '座位预约历史',
    description: '图书馆座位预约、签到与退座历史记录',
  ),
  'campus_card': AppNavPageInfo(
    id: 'campus_card',
    title: '一校通',
    description: '校园卡综合服务门户网站',
  ),
  'workspace': AppNavPageInfo(
    id: 'workspace',
    title: '融合门户',
    description: '校园融合门户工作台',
  ),

  // 设置与个人
  'settings': AppNavPageInfo(
    id: 'settings',
    title: '设置主页',
    description: '应用系统设置总览',
  ),
  'notification_settings': AppNavPageInfo(
    id: 'notification_settings',
    title: '通知提醒设置',
    description: '上课提醒、作业提醒与实况通知配置',
  ),
  'timetable_settings': AppNavPageInfo(
    id: 'timetable_settings',
    title: '课表设置',
    description: '课表自动同步与开学第一周周一指定',
  ),
  'appearance_settings': AppNavPageInfo(
    id: 'appearance_settings',
    title: '外观设置',
    description: '界面布局、首页按键与功能模块自定义',
  ),
  'language_settings': AppNavPageInfo(
    id: 'language_settings',
    title: '语言设置',
    description: '多语言与方言切换',
  ),
  'ai_settings': AppNavPageInfo(
    id: 'ai_settings',
    title: 'AI 助理设置',
    description: '大模型端点、API Key 与模型参数配置',
  ),
  'ai_memory': AppNavPageInfo(
    id: 'ai_memory',
    title: 'AI 记忆管理',
    description: '查看与管理 AI 沉淀的用户长期记忆',
  ),
  'data_sync_settings': AppNavPageInfo(
    id: 'data_sync_settings',
    title: '数据同步设置',
    description: '云端数据备份与恢复',
  ),
  'campus_proxy_settings': AppNavPageInfo(
    id: 'campus_proxy_settings',
    title: '代理设置',
    description: '校园网络代理模式（自动 / 直连 / WebVPN）',
  ),
  'widget_settings': AppNavPageInfo(
    id: 'widget_settings',
    title: '桌面小组件设置',
    description: '桌面 Widget 快捷功能排序与配置',
  ),
  'button_reorder': AppNavPageInfo(
    id: 'button_reorder',
    title: '功能按键排序',
    description: '首页常用功能入口顺序调整',
  ),
  'timetable_subscription': AppNavPageInfo(
    id: 'timetable_subscription',
    title: '课表日历订阅',
    description: '课表 ICS 云端日历订阅链接管理',
  ),
  'about': AppNavPageInfo(
    id: 'about',
    title: '关于自在东湖',
    description: '应用版本信息、作者与项目简介',
  ),
  'oss_licenses': AppNavPageInfo(
    id: 'oss_licenses',
    title: '开源声明',
    description: '第三方开源组件许可证声明',
  ),
  'user_agreement': AppNavPageInfo(
    id: 'user_agreement',
    title: '用户协议',
    description: '应用使用条款与免责声明',
  ),
  'privacy_policy': AppNavPageInfo(
    id: 'privacy_policy',
    title: '隐私政策',
    description: '账号数据、本地存储与权限使用说明',
  ),
  'help_feedback': AppNavPageInfo(
    id: 'help_feedback',
    title: '帮助与反馈',
    description: '使用帮助、问题反馈与联系作者',
  ),
  'profile': AppNavPageInfo(
    id: 'profile',
    title: '个人中心',
    description: '个人资料入口、设置、帮助与反馈、开始引导、关于与退出登录',
  ),
  'profile_info': AppNavPageInfo(
    id: 'profile_info',
    title: '个人信息',
    description: '学籍与寝室信息',
  ),
  'profile_more': AppNavPageInfo(
    id: 'profile_more',
    title: '更多',
    description: '设置、帮助与反馈、开始引导与关于',
  ),
  'login': AppNavPageInfo(
    id: 'login',
    title: '登录',
    description: '统一身份认证登录界面',
  ),
};
