import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/auth_state.dart';
import '../../features/cloudisk/providers/cloud_sync_prompt_controller.dart';
import '../../features/cloudisk/services/cloud_backup_manager.dart';
import '../../features/ehall/providers/ehall_order_cache_provider.dart';
import '../../features/ehall/screens/ehall_order_detail_screen.dart';
import '../../features/exam/providers/exam_provider.dart';
import '../../features/exam/services/exam_storage.dart';
import '../../features/home/models/home_feed_models.dart';
import '../../features/home/providers/home_hooks.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../../features/homework/providers/homework_provider.dart';
import '../../features/homework/screens/homework_screen.dart';
import '../../features/leave/models/leave_models.dart';
import '../../features/leave/providers/leave_cache_provider.dart';
import '../../features/leave/screens/leave_detail_screen.dart';
import '../../features/library/models/library_models.dart';
import '../../features/library/providers/library_provider.dart';
import '../../features/notice/providers/notice_provider.dart';
import '../../features/notice/screens/notice_list_screen.dart';
import '../../features/profile/models/appearance_state.dart';
import '../../features/profile/providers/appearance_provider.dart';
import '../../features/profile/services/backup_provider_refresh.dart';
import '../../features/questionnaire/models/questionnaire_models.dart';
import '../../features/questionnaire/providers/questionnaire_cache_provider.dart';
import '../../features/questionnaire/screens/questionnaire_detail_screen.dart';
import '../../features/repairs/providers/repair_cache_provider.dart';
import '../../features/repairs/screens/repair_detail_screen.dart';
import '../../features/timetable/providers/timetable_settings_provider.dart';
import '../../features/timetable/providers/timetable_status_provider.dart';
import '../../features/timetable/screens/timetable_screen.dart';
import '../../features/workspace/providers/campus_card_cache_provider.dart';
import '../../features/workspace/providers/electricity_cache_provider.dart';
import '../../features/workspace/screens/functions_screen.dart';
import '../../features/workspace/screens/webview_detail_screen.dart';
import '../../features/workspace/services/campus_card_service.dart';
import '../../features/workspace/services/wanxiao_ble_bridge.dart';
import '../router/app_route_registry.dart';
import '../services/home_timetable_preview_loader.dart';

/// Home feature hook overrides.
List<Override> buildHomeOverrides() {
  const previewLoader = HomeTimetablePreviewLoader();
  return [
    homeEmbeddedBuilderProvider.overrideWith(
      (ref) => (routePath, extra) {
        final id = routePath.startsWith('/') ? routePath.substring(1) : routePath;
        if (id == 'repair_detail' && extra is RepairOrder) {
          return RepairDetailScreen(order: extra);
        }
        if (id == 'ehall_order_detail' && extra is EhallOrderItem) {
          return EhallOrderDetailScreen(
            orderId: extra.id,
            orderType: extra.type,
            processInstanceId: extra.processInstanceId,
            fallbackTitle: extra.title.isNotEmpty
                ? extra.title
                : extra.serviceCatalogName,
          );
        }
        if (id == 'leave_detail' && extra is LeaveRecord) {
          return LeaveDetailScreen(item: extra);
        }
        if (id == 'questionnaire_detail' && extra is QuestionnaireItem) {
          return QuestionnaireDetailScreen(item: extra);
        }
        if (id == 'webview' && extra is Map<String, dynamic>) {
          return WebViewDetailScreen(
            title: extra['title'] as String,
            url: extra['url'] as String,
            homeUrl: extra['homeUrl'] as String?,
            userAgent: extra['userAgent'] as String?,
            showAppBar: (extra['showAppBar'] as bool?) ?? true,
            showWebBack: (extra['showWebBack'] as bool?) ?? false,
            appBarColor: extra['appBarColor'] as Color?,
            allowExternalLinks: (extra['allowExternalLinks'] as bool?) ?? false,
          );
        }
        return AppRouteRegistry.createScreenWidget(
          id,
          extra is Map<String, dynamic> ? extra : null,
        );
      },
    ),
    homeTabWidgetsProvider.overrideWithValue(
      const [
        TimetableScreen(),
        HomeworkScreen(),
        NoticeListScreen(),
        FunctionsScreen(),
      ],
    ),
    homeSyncCloudBackupProvider.overrideWith(
      (ref) => () => ref.read(cloudBackupManagerProvider).syncNow(),
    ),
    homePullCloudBackupIfNeededProvider.overrideWith(
      (ref) => () async {
        final pulled =
            await ref.read(cloudBackupManagerProvider).pullIfRemoteNewer();
        if (pulled != null) {
          await BackupProviderRefresh.refreshAfterRestore(ref, pulled);
        }
      },
    ),
    homeGetLastSeenGuideVersionProvider.overrideWith(
      (ref) => (key) =>
          ref.read(cloudBackupManagerProvider).getLastSeenGuideVersion(key),
    ),
    homeCloudSyncPromptPendingProvider.overrideWith(
      (ref) => ref.watch(cloudSyncPromptPendingProvider),
    ),
    homePrewarmPaymentCodeProvider.overrideWith(
      (ref) => () => ref.read(campusCardServiceProvider).fetchPaymentCode(),
    ),
    homeCampusCardUrlProvider.overrideWith(
      (ref) => () => ref.read(campusCardServiceProvider).getCampusCardHomeUrl(),
    ),
    homeKeychainLaunchProvider.overrideWith(
      (ref) => () async {
        final url =
            await ref.read(campusCardServiceProvider).resolveKeychainEntryUrl();
        if (url == null) return null;
        return (url: url, userAgent: WanxiaoBleBridge.platformUserAgent);
      },
    ),
    homeRefreshDetailCachesProvider.overrideWith(
      (ref) => () {
        ref.read(campusCardCacheProvider.notifier).refresh();
        ref.read(electricityCacheProvider.notifier).refresh();
        ref.read(leaveCacheProvider.notifier).refresh();
        ref.read(repairCacheProvider.notifier).refresh();
        ref.read(ehallOrderCacheProvider.notifier).refresh();
        ref.read(questionnaireCacheProvider.notifier).refresh();
      },
    ),
    homeTimetableStatusTickProvider.overrideWith(
      (ref) => ref.watch(timetableStatusProvider) ? 1 : 0,
    ),
    homeRefreshAllFeedsProvider.overrideWith(
      (ref) => () async {
        final auth = ref.read(authStateProvider);
        final futures = <Future<void>>[
          ref.read(examProvider.notifier).refresh(),
          ref.read(cachedLibraryReserveProvider.notifier).refresh(),
          ref.read(leaveCacheProvider.notifier).refresh(),
          ref.read(repairCacheProvider.notifier).refresh(),
          ref.read(ehallOrderCacheProvider.notifier).refresh(),
          ref.read(questionnaireCacheProvider.notifier).refresh(),
          ref.read(campusCardCacheProvider.notifier).refresh(),
          ref.read(electricityCacheProvider.notifier).refresh(),
          ref.read(timetableStatusProvider.notifier).refresh(),
          ref.read(noticeProvider.notifier).refresh(),
        ];
        if (auth.username != null) {
          futures.add(ref.read(homeworkProvider.notifier).refresh(auth.username!));
        }
        await Future.wait(futures);
      },
    ),
    homeAppearanceConfigProvider.overrideWith((ref) {
      final appearance = ref.watch(appearanceProvider);
      return HomeAppearanceConfig(
        feedOrder: appearance.feedItems
            .where((item) => item.isVisible)
            .map((item) => item.id)
            .toList(),
        feedAutoSort: appearance.feedAutoSort,
        homeItems: appearance.homeItems
            .map(
              (item) => HomeQuickActionItem(
                id: item.id,
                label: item.label,
                icon: item.icon,
                color: item.color,
                svgAsset: item.svgAsset,
                isVisible: item.isVisible,
                titleBuilder: (ctx) => item.getLocalizedTitle(ctx),
              ),
            )
            .toList(),
      );
    }),
    homeTimetablePreviewLoaderProvider.overrideWith(
      (ref) => previewLoader.load,
    ),
    homeExamsProvider.overrideWith((ref) {
      final now = DateTime.now();
      final firstWeekMondayIso =
          ref.watch(timetableDisplaySettingsProvider).manualFirstWeekMondayIso;
      final firstWeekMonday = firstWeekMondayIso != null
          ? DateTime.tryParse(firstWeekMondayIso)
          : null;
      return ref.watch(examProvider).whenData(
            (exams) => exams
                .map(
                  (e) => HomeExamItem(
                    title: e.title,
                    courseName: e.courseName,
                    time: e.time,
                    location: e.location,
                    status: e.status,
                    detailUrl: e.detailUrl,
                    isCurrentSemester: e.isCurrentSemester(
                          firstWeekMonday: firstWeekMonday,
                          referenceTime: now,
                        ) ||
                        e.isManual,
                    isExpired: ExamStorage.isExamExpired(e, now),
                  ),
                )
                .toList(),
          );
    }),
    homeHomeworksProvider.overrideWith((ref) {
      return ref.watch(homeworkProvider).whenData(
            (homeworks) => homeworks
                .map(
                  (h) => HomeHomeworkItem(
                    id: h.id,
                    title: h.title,
                    courseName: h.courseName,
                    endTime: h.endTime,
                    isPending: h.status == HomeworkStatus.pending,
                    isManual: h.isManual,
                    detailUrl: h.dataUrl,
                  ),
                )
                .toList(),
          );
    }),
    homeLibraryReservesProvider.overrideWith((ref) {
      return ref.watch(cachedLibraryReserveProvider).whenData(
            (reserves) => reserves
                .map(
                  (r) => HomeLibraryReserveItem(
                    id: r.id,
                    seatNum: r.seatNum,
                    fullRoomName: r.fullRoomName,
                    thirdLevelName: r.thirdLevelName,
                    today:
                        '${r.startTime.year}-${r.startTime.month.toString().padLeft(2, '0')}-${r.startTime.day.toString().padLeft(2, '0')}',
                    startTime: r.startTime,
                    endTime: r.endTime,
                    isCancelledOrCompleted:
                        r.reserveStatus == ReserveStatus.cancelled ||
                            r.reserveStatus == ReserveStatus.completed,
                    canSignBack: r.reserveStatus.canSignBack,
                    rawPayload: r,
                  ),
                )
                .toList(),
          );
    }),
    homeLeavesProvider.overrideWith((ref) {
      return ref.watch(leaveCacheProvider).whenData(
            (leaves) => leaves
                .map(
                  (l) => HomeLeaveItem(
                    id: l.id,
                    typeName: l.typeName,
                    timeRange: l.timeRange,
                    startTime: l.startTime,
                    endTime: l.endTime,
                    auditStatus: l.auditStatus,
                    auditStatusName: l.auditStatusName,
                    auditResultName: l.auditResultName,
                    isApproved: l.auditStatus == '2',
                    isRejected: l.auditStatus == '3',
                    rawPayload: l,
                  ),
                )
                .toList(),
          );
    }),
    homeRepairsProvider.overrideWith((ref) {
      return ref.watch(repairCacheProvider).whenData(
            (repairs) => repairs
                .map(
                  (r) => HomeRepairItem(
                    id: r.id,
                    title: r.title,
                    statusName: r.status,
                    address: r.department,
                    submitTime: r.createdAt?.toIso8601String() ?? '',
                    createdAt: r.createdAt,
                    rawPayload: r,
                  ),
                )
                .toList(),
          );
    }),
    homeEhallOrdersProvider.overrideWith((ref) {
      return ref.watch(ehallOrderCacheProvider).whenData(
            (orders) => orders
                .map(
                  (o) => HomeEhallOrderItem(
                    id: o.id,
                    title: o.title.isNotEmpty
                        ? o.title
                        : o.serviceCatalogName,
                    statusName: o.flowStatusDisplayName,
                    submitTime:
                        (o.startTime ?? o.createTime)?.toIso8601String() ?? '',
                    createdAt: o.startTime ?? o.createTime,
                    rawPayload: o,
                  ),
                )
                .toList(),
          );
    }),
    homeQuestionnairesProvider.overrideWith((ref) {
      return ref.watch(questionnaireCacheProvider).whenData(
            (items) => items
                .map(
                  (q) => HomeQuestionnaireItem(
                    id: q.dm,
                    title: q.title,
                    timeRange: q.timeRange,
                    endTime: q.endTime,
                    statusName: q.isSubmitted ? '已提交' : '未提交',
                    isSubmitted: q.isSubmitted,
                    isExpired: q.isExpired,
                    rawPayload: q,
                  ),
                )
                .toList(),
          );
    }),
    homeBalanceProvider.overrideWith((ref) {
      final cardAsync = ref.watch(campusCardCacheProvider);
      final cardInfo = cardAsync.valueOrNull;
      final eleState = ref.watch(electricityCacheProvider);
      final slots = <HomeElectricitySlot>[];
      for (var i = 0; i < eleState.rooms.length; i++) {
        final room = eleState.rooms[i];
        if (room == null) continue;
        final balance = i < eleState.balances.length ? eleState.balances[i] : null;
        slots.add(
          HomeElectricitySlot(
            slot: i,
            areaName: room.areaName,
            buildingName: room.buildingName,
            roomName: room.roomName,
            roomId: room.roomId,
            rawBalance: balance?.balance,
          ),
        );
      }
      final firstBalance = slots.isNotEmpty && slots.first.rawBalance != null
          ? double.tryParse(slots.first.rawBalance!)
          : null;
      return HomeBalanceData(
        cardName: cardInfo?.name,
        cardIdSerial: cardInfo?.idserial,
        cardBalanceText: cardInfo?.balance,
        electricityBalance: firstBalance,
        electricitySlots: slots,
        hasCardInfo: cardInfo != null,
        isCardLoading: cardAsync.isLoading,
        isElectricityLoading: eleState.isLoading,
        hasCardError: cardAsync.hasError,
        hasElectricityError: eleState.error != null,
      );
    }),
    homeLibrarySignInProvider.overrideWith(
      (ref) => (item) async {
        final raw = item.rawPayload;
        if (raw is! LibraryReserveModel) return false;
        return ref.read(cachedLibraryReserveProvider.notifier).signInSeat(raw);
      },
    ),
    homeLibrarySignBackProvider.overrideWith(
      (ref) => (item) async {
        final raw = item.rawPayload;
        if (raw is! LibraryReserveModel) return false;
        return ref.read(cachedLibraryReserveProvider.notifier).signBackSeat(raw);
      },
    ),
    homeLibraryCancelProvider.overrideWith(
      (ref) => (reserveId) => ref
          .read(cachedLibraryReserveProvider.notifier)
          .cancelReservation(reserveId),
    ),
  ];
}
