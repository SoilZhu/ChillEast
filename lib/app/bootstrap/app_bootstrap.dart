import 'dart:async';
import 'dart:io';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:intl/date_symbol_data_local.dart';
import '../../core/network/dio_client.dart';
import '../../app/session_lifecycle_bootstrap.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/background_worker.dart';
import '../../core/services/live_scheduler.dart';
import '../../core/services/update_service.dart';
import '../../core/services/webview_cache_service.dart';

class AppBootstrap {
  const AppBootstrap._();

  static Future<void> initialize() async {
    if (Platform.isAndroid) {
      final picker = ImagePickerPlatform.instance;
      if (picker is ImagePickerAndroid) picker.useAndroidPhotoPicker = true;
    }
    if (Platform.isAndroid) {
      final picker = ImagePickerPlatform.instance;
      if (picker is ImagePickerAndroid) picker.useAndroidPhotoPicker = true;
    }
    await Future.wait([
      initializeDateFormatting('zh_CN', null),
      initializeDateFormatting('en', null),
      initializeDateFormatting('ja', null),
      initializeDateFormatting('es', null),
      initializeDateFormatting('fr', null),
      initializeDateFormatting('pt', null),
      initializeDateFormatting('ru', null),
    ]);
    try {
      await DioClient().initialize().timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('⚠️ Network initialization failed: $e');
    }
    bootstrapSessionLifecycle();
  }

  static void initializeAfterFirstFrame() {
    unawaited(_initializeAfterFirstFrame());
  }

  static Future<void> _initializeAfterFirstFrame() async {
    await Future.wait([_initializeBackgroundWorker(), _initializeNotifications()]);
    unawaited(UpdateService.cleanHistoricalApks());
    unawaited(WebViewCacheService.autoPruneCacheOnStartup());
    unawaited(AnalyticsService.ping());
    try { LiveScheduler().start(); } catch (e) { debugPrint('⚠️ LiveScheduler start failed: $e'); }
    try {
      await BackgroundWorker.ensurePeriodicReschedule().timeout(const Duration(seconds: 3));
    } catch (e) { debugPrint('⚠️ Workmanager register failed: $e'); }
  }

  static Future<void> _initializeBackgroundWorker() async {
    try { await BackgroundWorker.initialize().timeout(const Duration(seconds: 5)); }
    catch (e) { debugPrint('⚠️ Workmanager initialization failed: $e'); }
  }

  static Future<void> _initializeNotifications() async {
    try { await NotificationService().init().timeout(const Duration(seconds: 5)); }
    catch (e) { debugPrint('⚠️ Notification initialization failed: $e'); }
  }
}
