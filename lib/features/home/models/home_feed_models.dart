import 'package:flutter/material.dart';

/// Lightweight, feature-agnostic view models for `features/home` so it never
/// imports models from other feature modules.

class HomeCourseItem {
  final String name;
  final String classroom;
  final String teacher;
  final String weeks;
  final int dayOfWeek;
  final int startPeriod;
  final int endPeriod;
  final String startTimeText;
  final String endTimeText;
  final Color color;

  const HomeCourseItem({
    required this.name,
    required this.classroom,
    required this.teacher,
    required this.weeks,
    required this.dayOfWeek,
    required this.startPeriod,
    required this.endPeriod,
    required this.startTimeText,
    required this.endTimeText,
    required this.color,
  });
}

class HomeTimetablePreviewData {
  final List<HomeCourseItem> courses;
  final bool? isShowingTomorrow;
  final DateTime? previewDate;

  const HomeTimetablePreviewData({
    this.courses = const [],
    this.isShowingTomorrow,
    this.previewDate,
  });
}

class HomeExamItem {
  final String title;
  final String courseName;
  final DateTime? time;
  final String? location;
  final String status;
  final String detailUrl;
  final bool isCurrentSemester;
  final bool isExpired;

  const HomeExamItem({
    required this.title,
    required this.courseName,
    this.time,
    this.location,
    this.status = '',
    this.detailUrl = '',
    this.isCurrentSemester = true,
    this.isExpired = false,
  });
}

class HomeHomeworkItem {
  final String id;
  final String title;
  final String courseName;
  final DateTime? endTime;
  final bool isPending;
  final bool isManual;
  final String detailUrl;

  const HomeHomeworkItem({
    required this.id,
    required this.title,
    required this.courseName,
    this.endTime,
    this.isPending = true,
    this.isManual = false,
    this.detailUrl = '',
  });
}

class HomeLibraryReserveItem {
  final int id;
  final String seatNum;
  final String fullRoomName;
  final String thirdLevelName;
  final String today;
  final DateTime startTime;
  final DateTime endTime;
  final bool isCancelledOrCompleted;
  final bool canSignBack;
  final Object? rawPayload;

  const HomeLibraryReserveItem({
    required this.id,
    required this.seatNum,
    required this.fullRoomName,
    required this.thirdLevelName,
    required this.today,
    required this.startTime,
    required this.endTime,
    this.isCancelledOrCompleted = false,
    this.canSignBack = false,
    this.rawPayload,
  });
}

class HomeLeaveItem {
  final String id;
  final String typeName;
  final String timeRange;
  final String startTime;
  final String endTime;
  final String auditStatus;
  final String auditStatusName;
  final String auditResultName;
  final bool isApproved;
  final bool isRejected;
  final String Function(BuildContext context)? localizedDurationBuilder;
  final String Function(BuildContext context)? localizedStatusBuilder;
  final Object? rawPayload;

  const HomeLeaveItem({
    required this.id,
    this.typeName = '',
    this.timeRange = '',
    required this.startTime,
    required this.endTime,
    this.auditStatus = '',
    this.auditStatusName = '',
    this.auditResultName = '',
    this.isApproved = false,
    this.isRejected = false,
    this.localizedDurationBuilder,
    this.localizedStatusBuilder,
    this.rawPayload,
  });

  String getLocalizedDuration(BuildContext context) =>
      localizedDurationBuilder?.call(context) ?? '';

  String getLocalizedStatus(BuildContext context) =>
      localizedStatusBuilder?.call(context) ?? auditStatusName;
}

class HomeRepairItem {
  final String id;
  final String title;
  final String statusName;
  final String address;
  final String submitTime;
  final DateTime? createdAt;
  final Object? rawPayload;

  const HomeRepairItem({
    required this.id,
    required this.title,
    required this.statusName,
    this.address = '',
    this.submitTime = '',
    this.createdAt,
    this.rawPayload,
  });
}

class HomeEhallOrderItem {
  final String id;
  final String title;
  final String statusName;
  final String submitTime;
  final DateTime? createdAt;
  final Object? rawPayload;

  const HomeEhallOrderItem({
    required this.id,
    required this.title,
    required this.statusName,
    this.submitTime = '',
    this.createdAt,
    this.rawPayload,
  });
}

class HomeQuestionnaireItem {
  final String id;
  final String title;
  final String timeRange;
  final String endTime;
  final String statusName;
  final bool isSubmitted;
  final bool isExpired;
  final Object? rawPayload;

  const HomeQuestionnaireItem({
    required this.id,
    required this.title,
    this.timeRange = '',
    this.endTime = '',
    this.statusName = '',
    this.isSubmitted = false,
    this.isExpired = false,
    this.rawPayload,
  });
}

class HomeElectricitySlot {
  final int slot;
  final String areaName;
  final String buildingName;
  final String roomName;
  final String roomId;
  final String? rawBalance;

  const HomeElectricitySlot({
    required this.slot,
    this.areaName = '',
    this.buildingName = '',
    this.roomName = '',
    this.roomId = '',
    this.rawBalance,
  });
}

class HomeBalanceData {
  final String? cardName;
  final String? cardIdSerial;
  final String? cardBalanceText;
  final double? electricityBalance;
  final List<HomeElectricitySlot> electricitySlots;
  final bool hasCardInfo;
  final bool isCardLoading;
  final bool isElectricityLoading;
  final bool hasCardError;
  final bool hasElectricityError;

  const HomeBalanceData({
    this.cardName,
    this.cardIdSerial,
    this.cardBalanceText,
    this.electricityBalance,
    this.electricitySlots = const [],
    this.hasCardInfo = false,
    this.isCardLoading = false,
    this.isElectricityLoading = false,
    this.hasCardError = false,
    this.hasElectricityError = false,
  });
}

class HomeQuickActionItem {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  final String? svgAsset;
  final bool isVisible;
  final String Function(BuildContext context)? titleBuilder;

  const HomeQuickActionItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    this.svgAsset,
    this.isVisible = true,
    this.titleBuilder,
  });

  String getLocalizedTitle(BuildContext context) =>
      titleBuilder?.call(context) ?? label;
}

class HomeAppearanceConfig {
  final List<String> feedOrder;
  final bool feedAutoSort;
  final List<HomeQuickActionItem> homeItems;

  const HomeAppearanceConfig({
    this.feedOrder = const [
      'feed_quick',
      'feed_library',
      'feed_agenda',
      'feed_homework',
      'feed_leave',
      'feed_repair',
      'feed_ehall_order',
      'feed_questionnaire',
      'feed_electricity',
      'feed_campus_card',
    ],
    this.feedAutoSort = true,
    this.homeItems = const [],
  });
}
