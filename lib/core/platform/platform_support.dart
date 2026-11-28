import 'dart:io';

/// 平台能力开关。
///
/// 把“手机专属”的能力集中在这里，Windows 上统一降级，
/// 避免到处出现 MissingPluginException。
class PlatformSupport {
  PlatformSupport._();

  static bool get isWindows => Platform.isWindows;
  static bool get isMobile => Platform.isAndroid || Platform.isIOS;

  /// 本地通知（课程 / 作业 / 考试 / 图书馆提醒）。
  /// 手机用 flutter_local_notifications，Windows 用 local_notifier + 自建调度器。
  static bool get supportsLocalNotifications => isMobile || isWindows;

  /// 后台周期任务（workmanager 只有 Android/iOS 实现）。
  static bool get supportsBackgroundWork => isMobile;

  /// 相机扫码（mobile_scanner 只有手机实现）。
  static bool get supportsCameraScanner => isMobile;

  /// 应用内安装 APK（仅 Android）。
  static bool get supportsApkInstall => Platform.isAndroid;

  /// 原生启动图（flutter_native_splash 只有 Android/iOS/Web）。
  static bool get supportsNativeSplash => isMobile;
}
