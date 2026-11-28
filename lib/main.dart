import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/network/dio_client.dart';
import 'features/home/screens/main_scaffold.dart';
import 'features/onboarding/screens/onboarding_screen.dart';
import 'core/state/auth_state.dart';
import 'core/services/notification_service.dart';
import 'core/services/analytics_service.dart';
import 'core/services/app_navigator.dart';
import 'core/services/background_worker.dart';
import 'core/services/live_scheduler.dart';
import 'core/services/update_service.dart';
import 'core/services/webview_cache_service.dart';
import 'core/services/windows_notification_scheduler.dart';
import 'core/state/locale_provider.dart';
import 'core/utils/l10n_extension.dart';
import 'core/utils/fallback_localizations_delegate.dart';
import 'l10n/app_localizations.dart';

import 'package:flutter_native_splash/flutter_native_splash.dart';

void main() async {
  // Windows 后台通知守护：计划任务以无窗口方式调用，检查一次到期提醒后退出。
  if (Platform.isWindows &&
      Platform.environment['CHILLEAST_NOTIFY_DAEMON'] == '1') {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await WindowsNotificationScheduler.instance
          .runDaemonOnce()
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
    // 直接结束进程，避开 Flutter 引擎退出时 dcomp.dll 的 fail-fast。
    Process.killPid(pid);
    exit(0);
  }

  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  if (Platform.isAndroid) {
    final ImagePickerPlatform picker = ImagePickerPlatform.instance;
    if (picker is ImagePickerAndroid) {
      picker.useAndroidPhotoPicker = true;
    }
  }

  // Only keep the lightweight dependencies needed before the first frame.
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

  runApp(const ProviderScope(child: LiveHunauApp()));

  // These plugins are not required to render or authenticate. Initializing
  // them after runApp removes their platform-channel work from the splash.
  unawaited(_initializeAfterFirstFrame());
}

Future<void> _initializeAfterFirstFrame() async {

  await Future.wait([
    _initializeBackgroundWorker(),
    _initializeNotifications(),
  ]);
  // 自动清理历史 APK 安装包，释放存储空间
  unawaited(UpdateService.cleanHistoricalApks());
  // 自动轻量维护并清理 WebView 磁盘缓存
  unawaited(WebViewCacheService.autoPruneCacheOnStartup());
  // 匿名活跃度打点（每次启动在用户同意下向 analysis.soilzhu.su 叮一下）
  unawaited(AnalyticsService.ping());
  // 实时卡：前台 tick + 原生闹钟编排（内部自带 try/catch，不阻塞启动）
  try {
    LiveScheduler().start();
  } catch (e) {
    debugPrint('⚠️ LiveScheduler start failed: $e');
  }
  try {
    await BackgroundWorker.ensurePeriodicReschedule()
        .timeout(const Duration(seconds: 3));
  } catch (e) {
    debugPrint('⚠️ Workmanager register failed: $e');
  }
}

Future<void> _initializeBackgroundWorker() async {
  try {
    await BackgroundWorker.initialize().timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('⚠️ Workmanager initialization failed: $e');
  }
}

Future<void> _initializeNotifications() async {
  try {
    await NotificationService().init().timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('⚠️ Notification initialization failed: $e');
  }
}

class LiveHunauApp extends ConsumerWidget {
  const LiveHunauApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final locale = ref.watch(localeProvider);

    return MaterialApp(
      navigatorKey: AppNavigator.navigatorKey,
      title: 'ChillEast',
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        useMaterial3: true,
        primaryColor: const Color(0xFF09C489),
        fontFamily: 'sans-serif',
        splashFactory: InkRipple.splashFactory,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF09C489),
          primary: const Color(0xFF09C489),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          titleTextStyle: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          iconTheme: IconThemeData(color: Colors.black),
        ),
        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          color: Colors.white,
          surfaceTintColor: Colors.white,
        ),
        bottomNavigationBarTheme: BottomNavigationBarThemeData(
          backgroundColor: Colors.white,
          selectedItemColor: const Color(0xFF09C489),
          unselectedItemColor: Colors.grey,
          selectedLabelStyle:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          unselectedLabelStyle: const TextStyle(fontSize: 12),
          type: BottomNavigationBarType.fixed,
          elevation: 8,
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(6)),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          filled: true,
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(
          color: const Color(0xFF09C489),
          linearTrackColor: const Color(0xFF09C489).withOpacity(0.2),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF09C489),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(6)),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        primaryColor: const Color(0xFF09C489),
        fontFamily: 'sans-serif',
        splashFactory: InkRipple.splashFactory,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF09C489),
          brightness: Brightness.dark,
          primary: const Color(0xFF09C489),
          onPrimary: Colors.black,
        ),
        scaffoldBackgroundColor: const Color(0xFF121212),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          backgroundColor: Color(0xFF121212),
          surfaceTintColor: Color(0xFF121212),
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          iconTheme: IconThemeData(color: Colors.white),
        ),
        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          color: const Color(0xFF1E1E1E),
          surfaceTintColor: const Color(0xFF1E1E1E),
        ),
        bottomNavigationBarTheme: BottomNavigationBarThemeData(
          backgroundColor: const Color(0xFF1E1E1E),
          selectedItemColor: const Color(0xFF09C489),
          unselectedItemColor: Colors.white54,
          selectedLabelStyle:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          unselectedLabelStyle: const TextStyle(fontSize: 12),
          type: BottomNavigationBarType.fixed,
          elevation: 8,
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: Color(0xFF1E1E1E),
          surfaceTintColor: Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(6)),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Color(0xFF1E1E1E),
          surfaceTintColor: Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          filled: true,
          fillColor: Colors.white.withOpacity(0.05),
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(
          color: const Color(0xFF09C489),
          linearTrackColor: const Color(0xFF09C489).withOpacity(0.2),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF09C489),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ),
      home: Builder(
        builder: (context) => Container(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            child: _buildHome(context, ref, authState),
          ),
        ),
      ),
    );
  }

  Widget _buildHome(BuildContext context, WidgetRef ref, AuthState authState) {
    if (!authState.isInitialized && authState.status == AuthStatus.authenticating) {
      return const SizedBox.shrink();
    }

    if (!authState.hasAccount) {
      return const OnboardingScreen(key: ValueKey('onboarding'));
    }

    return const MainScaffold(key: ValueKey('main'));
  }
}