import '../../core/platform/platform_info.dart';

import 'package:chilleast_core/chilleast_core.dart' as core;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../app_settings_bootstrap.dart';
import '../../core/adapters/host_ports_adapters.dart';
import '../../core/network/cookie_manager.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/server_api_client.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/background_worker.dart';
import '../../core/services/live_scheduler.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/update_service.dart';
import '../../core/services/webview_cache_service.dart';
import '../../core/storage/local_key_value_store.dart';
import '../../core/utils/secure_storage_helper.dart';
import 'background_reschedule_dispatcher.dart';

/// 单个启动任务：只描述"做什么"，不关心"何时调度"。
typedef StartupTask = Future<void> Function();

/// 启动任务集合：按首帧前 / 首帧后分组，交给 AppBootstrap 编排执行。
///
/// 具体服务调用都登记成稳定的具名函数，便于测试时替换成假任务；生产环境
/// 一律通过 [StartupTasks.production] 构造。
class StartupTasks {
  const StartupTasks({
    required this.beforeFirstFrame,
    required this.afterFirstFrame,
  });

  /// 首帧前必须完成的轻量工作（渲染与鉴权依赖）。
  final List<StartupTask> beforeFirstFrame;

  /// 不影响渲染、首帧后再跑的平台插件工作。
  final List<StartupTask> afterFirstFrame;

  /// 生产环境：逐个登记真实服务调用，顺序即为执行顺序。
  factory StartupTasks.production() => StartupTasks(
        beforeFirstFrame: [
          configurePlatformPickers,
          initializeDateFormats,
          initializeNetwork,
          initializeAppSettings,
        ],
        afterFirstFrame: [
          initializeBackgroundWorker,
          initializeNotifications,
          cleanHistoricalApks,
          autoPruneWebViewCache,
          pingAnalytics,
          startLiveScheduler,
          ensurePeriodicReschedule,
        ],
      );

  /// Mock / offline preview mode (`CHILLEAST_MOCK=true`): skips network & platform plugins.
  factory StartupTasks.mock() => StartupTasks(
        beforeFirstFrame: [
          initializeDateFormats,
          initializeAppSettings,
        ],
        afterFirstFrame: const [],
      );
}

/// 供入口读取的默认任务集合；测试可 override 成假任务。
final startupTasksProvider = Provider<StartupTasks>((ref) {
  return StartupTasks.production();
});

/// Android Photo Picker 配置（非 Android 平台直接跳过）。
Future<void> configurePlatformPickers() async {
  if (!AppPlatform.isAndroid) return;
  final picker = ImagePickerPlatform.instance;
  if (picker is ImagePickerAndroid) {
    picker.useAndroidPhotoPicker = true;
  }
}

/// 初始化 7 种界面语言的日期格式化数据。
Future<void> initializeDateFormats() => Future.wait([
      initializeDateFormatting('zh_CN', null),
      initializeDateFormatting('en', null),
      initializeDateFormatting('ja', null),
      initializeDateFormatting('es', null),
      initializeDateFormatting('fr', null),
      initializeDateFormatting('pt', null),
      initializeDateFormatting('ru', null),
    ]);

/// Shared network & core API instances initialized before [runApp] and bound
/// into [ProviderScope] via `buildAppProviderOverrides()`.
final core.ServerApiClient startupServerClient = core.ServerApiClient(
  baseUrl: kDefaultServerBaseUrl,
  keyValueStore:
      const LocalKeyValueStoreAdapter(SharedPreferencesKeyValueStore()),
  logger: appCampusLogger,
);

final core.WebVpnProxyController startupProxyController =
    core.WebVpnProxyController(logger: appCampusLogger);

final core.CampusApi startupCampusApi = kIsWeb
    ? core.ServerCampusApi(
        serverClient: startupServerClient,
        keyValueStore:
            const LocalKeyValueStoreAdapter(SharedPreferencesKeyValueStore()),
        credentialStore: SecureStorageCredentialStore(SecureStorageHelper()),
        logger: appCampusLogger,
      )
    : core.CampusApi(
        keyValueStore:
            const LocalKeyValueStoreAdapter(SharedPreferencesKeyValueStore()),
        authGateway: core.HunauAuthGateway(
          clientFactory: (jar) => core.CampusHttpClient(
            cookieJar: jar,
            logger: appCampusLogger,
            proxyController: startupProxyController,
          ),
        ),
        credentialStore: SecureStorageCredentialStore(SecureStorageHelper()),
        proxyController: startupProxyController,
        logger: appCampusLogger,
      );

final AppCookieManager startupCookieManager = AppCookieManager(
  campusCookieJar: startupCampusApi.cookieJar,
  keyValueStore: startupCampusApi.keyValueStore,
  onPersist: startupCampusApi.sessionManager.persistCookies,
);

final DioClient startupDioClient = DioClient(
  cookieManager: startupCookieManager,
  sessionDio: startupCampusApi.sessionDio,
);

/// 初始化网络客户端；失败只告警，不阻塞启动。
Future<void> initializeNetwork() async {
  try {
    final savedProxyMode = await const SharedPreferencesKeyValueStore()
        .getString('campus_proxy_mode');
    if (savedProxyMode != null && savedProxyMode.isNotEmpty) {
      startupProxyController.setMode(
        core.CampusProxyMode.fromStorage(savedProxyMode),
      );
    }
    await startupDioClient.initialize().timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('⚠️ Network initialization failed: $e');
  }
}

/// 将各 feature 的设置与备份能力接入应用设置服务。
Future<void> initializeAppSettings() async {
  bootstrapAppSettings();
}

/// 初始化 WorkManager；失败只告警。
Future<void> initializeBackgroundWorker() async {
  try {
    await BackgroundWorker.initialize(rescheduleCallbackDispatcher)
        .timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('⚠️ Workmanager initialization failed: $e');
  }
}

/// 初始化通知渠道；失败只告警。
Future<void> initializeNotifications() async {
  try {
    await NotificationService().init().timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('⚠️ Notification initialization failed: $e');
  }
}

/// 清理历史 APK（服务内部已静默容错）。
Future<void> cleanHistoricalApks() => UpdateService.cleanHistoricalApks();

/// 自动裁剪 WebView 磁盘缓存，保留会话数据（服务内部已静默容错）。
Future<void> autoPruneWebViewCache() =>
    WebViewCacheService.autoPruneCacheOnStartup();

/// 发送匿名活跃心跳（服务内部已静默容错）。
Future<void> pingAnalytics() => AnalyticsService.ping();

/// 启动直播提醒调度；失败只告警。
Future<void> startLiveScheduler() async {
  try {
    LiveScheduler().start();
  } catch (e) {
    debugPrint('⚠️ LiveScheduler start failed: $e');
  }
}

/// 确保 WorkManager 周期任务已注册；失败只告警。
Future<void> ensurePeriodicReschedule() async {
  try {
    await BackgroundWorker.ensurePeriodicReschedule()
        .timeout(const Duration(seconds: 3));
  } catch (e) {
    debugPrint('⚠️ Workmanager register failed: $e');
  }
}
