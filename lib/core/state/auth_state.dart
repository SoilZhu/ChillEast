import 'dart:async';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import 'package:path_provider/path_provider.dart';
import '../ai/services/ai_memory_storage.dart';
import '../network/cookie_manager.dart';
import '../services/home_widget_service.dart';
import '../services/webview_cache_service.dart';
import '../services/ydjwxt_auth_service.dart';
import '../utils/secure_storage_helper.dart';
import 'session_lifecycle_registry.dart';

/// 认证状态枚举
enum AuthStatus {
  unauthenticated, // 未登录
  authenticating, // 正在登录
  authenticated, // 已登录
}

/// 认证状态模型
class AuthState {
  final AuthStatus status;
  final String? errorMessage;
  final String? username;
  final String? realName;
  final String? uid;
  final String? avatarUrl;
  final bool isGuestMode;
  final bool isInitialized;

  const AuthState({
    required this.status,
    this.errorMessage,
    this.username,
    this.realName,
    this.uid,
    this.avatarUrl,
    this.isGuestMode = false,
    this.isInitialized = false,
  });

  /// 初始状态 - 未登录
  const AuthState.initial()
      : this(
            status: AuthStatus.unauthenticated,
            isGuestMode: false,
            isInitialized: true);

  /// 正在登录状态
  const AuthState.authenticating()
      : this(
            status: AuthStatus.authenticating,
            isGuestMode: false,
            isInitialized: false);

  /// 已登录状态
  const AuthState.authenticated({
    String? username,
    String? realName,
    String? uid,
    String? avatarUrl,
  }) : this(
          status: AuthStatus.authenticated,
          username: username,
          realName: realName,
          uid: uid,
          avatarUrl: avatarUrl,
        );

  /// 登录失败状态
  const AuthState.error(String message)
      : this(status: AuthStatus.unauthenticated, errorMessage: message);

  static const _sentinel = Object();

  /// 复制并修改状态
  AuthState copyWith({
    AuthStatus? status,
    Object? errorMessage = _sentinel,
    String? username,
    String? realName,
    String? uid,
    String? avatarUrl,
    bool? isGuestMode,
    bool? isInitialized,
  }) {
    return AuthState(
      status: status ?? this.status,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : (errorMessage as String?),
      username: username ?? this.username,
      realName: realName ?? this.realName,
      uid: uid ?? this.uid,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isGuestMode: isGuestMode ?? this.isGuestMode,
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }

  @override
  String toString() =>
      'AuthState(status: $status, errorMessage: $errorMessage, username: $username, realName: $realName, uid: $uid, avatarUrl: $avatarUrl, isGuestMode: $isGuestMode, isInitialized: $isInitialized)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthState &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          errorMessage == other.errorMessage &&
          username == other.username &&
          realName == other.realName &&
          uid == other.uid &&
          avatarUrl == other.avatarUrl &&
          isGuestMode == other.isGuestMode &&
          isInitialized == other.isInitialized;

  @override
  int get hashCode =>
      status.hashCode ^
      errorMessage.hashCode ^
      username.hashCode ^
      realName.hashCode ^
      uid.hashCode ^
      avatarUrl.hashCode ^
      isGuestMode.hashCode ^
      isInitialized.hashCode;

  /// 是否有本地保存的账号信息
  bool get hasAccount => username != null && username!.isNotEmpty;
}

/// 轻量认证状态派生 Provider，仅在已登录/未登录切换时通知订阅方，
/// 避免资料字段或中间态变化触发缓存刷新。
final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(
    authStateProvider.select((s) => s.status == AuthStatus.authenticated),
  );
});

/// AuthState Provider
final authStateProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

/// AuthNotifier - 管理认证状态
class AuthNotifier extends Notifier<AuthState> {
  final _logger = Logger();

  Timer? _splashTimeoutTimer;
  bool _disposed = false;
  bool get mounted => !_disposed;

  Ref get _ref => ref;
  SessionLifecycleHooks get _hooks => ref.read(sessionLifecycleHooksProvider);
  SessionAuthGateway get _authGateway => _hooks.resolveAuthGateway(ref);

  @override
  AuthState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _splashTimeoutTimer?.cancel();
      _splashTimeoutTimer = null;
    });

    // 5 秒超时保底，防止极端异常或底层平台通道死锁导致闪屏卡住
    _splashTimeoutTimer = Timer(const Duration(seconds: 5), () {
      FlutterNativeSplash.remove();
    });

    // 创建 Provider 时立即触发检查，确保异常时也能移除闪屏图
    Future.microtask(() async {
      try {
        await checkAuthStatus();
      } catch (e, stack) {
        _logger.e('💥 Unhandled error in checkAuthStatus: $e\n$stack');
        if (mounted) {
          state = const AuthState.initial().copyWith(isInitialized: true);
        }
      } finally {
        _splashTimeoutTimer?.cancel();
        _splashTimeoutTimer = null;
        FlutterNativeSplash.remove();
      }
    });

    return const AuthState.authenticating();
  }

  Future<void> checkAuthStatus() async {
    _logger.i('🔍 Initializing auth status...');

    try {
      // 登录服务负责每次登录前清理 Cookie，这里不再重复清理。
      // 没有保存凭据时仍单独清理，避免游客态残留旧会话。
      // 一次读取凭据和缓存资料，减少开屏阶段的安全存储调用。
      final snapshot = await ref.read(secureStorageHelperProvider).readAuthSnapshot();
      final hasCreds = snapshot.hasCredentials;
      final profile = snapshot.profile;
      final username = snapshot.username;

      if (!hasCreds) {
        try {
          await ref.read(appCookieManagerProvider).clearSsoCookies();
        } catch (e) {
          _logger.w('⚠️ Clear SSO cookies on unauthenticated failed: $e');
        }
        _logger.i('👋 No credentials found, stay unauthenticated');
        if (!mounted) return;
        state = const AuthState.initial().copyWith(isInitialized: true);
        FlutterNativeSplash.remove();
        return;
      }

      // 🚀 优化：先读取资料完成初始化，展示 UI，不要在白屏等登录结果
      state = AuthState.authenticated(
        username: username,
        realName: profile['realName'],
        uid: profile['uid'],
        avatarUrl: profile['avatarUrl'],
      ).copyWith(isInitialized: true, status: AuthStatus.authenticating);
      _logger.i('📱 Profile restored, marked as initialized');
      FlutterNativeSplash.remove();

      // 启动只做轻量会话探测：持久化 Cookie 仍然有效就直接复用，
      // 跳过整套登录链；只有探测到失效才走完整静默登录（会先清旧 Cookie 再重登）。
      try {
        if (await _authGateway.hasValidPersistedSession()) {
          _logger.i('✅ Persisted session valid, reusing cookies');
          if (!mounted) return;
          state = state.copyWith(status: AuthStatus.authenticated);
          _schedulePostLoginWork(username, includeLibrary: false);
          return;
        }
        _logger.i('⚠️ Persisted session expired, silent re-login...');
      } catch (e) {
        _logger.w('⚠️ Session probe failed ($e), falling back to silent login');
      }

      // 3. 异步尝试自动登录 (不影响/阻塞初始化状态)
      try {
        if (!mounted) return;
        state = state.copyWith(status: AuthStatus.authenticating);
        await _authGateway.silentLogin(
          username: snapshot.username,
          password: snapshot.password,
        );

        _logger.i('✅ Auto-login success, refreshing info...');
        if (!mounted) return;
        state = state.copyWith(status: AuthStatus.authenticated);

        // 首帧之后再启动非认证业务，避免和登录网络抢首屏资源。
        _schedulePostLoginWork(username, includeLibrary: false);
      } catch (e) {
        _logger.e('❌ Auto-login failed: $e');
        if (!mounted) return;

        // 4. 失败处理 - 保持已有资料，仅更新状态和错误信息
        String errorMsg = '登录异常: $e';
        if (e.toString().contains('AuthException') ||
            e.toString().contains('Unauthorized') ||
            e.toString().contains('密码错误')) {
          _logger.w('Credentials invalid, clearing storage');
          errorMsg = '凭据已失效，请重新登录';
        } else if (e.toString().contains('TimeoutException') ||
            e.toString().contains('timeout')) {
          _logger.w('Auto-login timeout');
          errorMsg = '登录超时(网速慢)，请尝试手动刷新';
        }

        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          errorMessage: errorMsg,
          isInitialized: true,
        );
      }
    } catch (e) {
      _logger.e('Error during checkAuthStatus: $e');
      if (mounted) {
        state = const AuthState.initial().copyWith(isInitialized: true);
      }
    } finally {
      FlutterNativeSplash.remove();
    }
  }

  void _schedulePostLoginWork(String? username,
      {required bool includeLibrary}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || state.status != AuthStatus.authenticated) return;
      unawaited(_runPostLoginWork(username, includeLibrary: includeLibrary));
    });
  }

  Future<void> _runPostLoginWork(String? username,
      {required bool includeLibrary}) async {
    // 1. 启动并在自动静默登录后，优先尝试拉取云端最新备份并覆盖应用到本地
    await _pullCloudBackupSilently();

    if (!mounted || state.status != AuthStatus.authenticated) return;
    _hooks.refreshFeatureDataOnLogin?.call(
      _ref,
      username: username,
      includeLibrary: includeLibrary,
    );
    unawaited(_refreshUserInfo());
    final syncTimetable = _hooks.syncTimetableSilently;
    if (syncTimetable != null) {
      unawaited(syncTimetable(_ref));
    }
  }

  /// 静默拉取云端最新备份并应用到本地
  Future<void> _pullCloudBackupSilently() async {
    final pullHook = _hooks.pullAndApplyCloudBackup;
    if (pullHook == null) return;
    try {
      final applied = await pullHook(_ref, () => mounted);
      if (applied && mounted) {
        _logger.i('☁️ Startup cloud backup pull completed and applied');
      }
    } catch (e) {
      _logger.w('⚠️ Silent cloud backup pull failed: $e');
    }
  }

  /// 刷新用户资料
  Future<void> _refreshUserInfo() async {
    try {
      final info = await _authGateway.fetchFullUserInfo();
      if (info.isNotEmpty) {
        if (!mounted) return;
        final realName = info['realName'];
        final username = info['username'];
        final uid = info['uid'];
        final avatarUrl = info['avatarUrl'];

        // 更新状态
        state = state.copyWith(
          username: username,
          realName: realName,
          uid: uid,
          avatarUrl: avatarUrl,
        );

        // 持久化到本地
        if (realName != null && uid != null) {
          await ref.read(secureStorageHelperProvider).saveProfileInfo(
            realName: realName,
            uid: uid,
            avatarUrl: avatarUrl,
          );
        }
      }
    } catch (e) {
      _logger.w('⚠️ Refresh user info failed: $e');
    }
  }

  /// 退出登录
  Future<void> logout() async {
    try {
      try {
        await _authGateway.logout();
      } catch (e) {
        _logger.w('⚠️ authServiceProvider.logout failed: $e');
      }

      for (final task in _hooks.logoutCleanupTasks) {
        try {
          await task.run(_ref);
        } catch (e) {
          _logger.w('⚠️ ${task.name} failed: $e');
        }
      }

      // 退出登录时清空 AI 记忆
      try {
        await AiMemoryStorage().clearAll();
      } catch (e) {
        _logger.w('⚠️ clear AI memory failed: $e');
      }

      // 退出登录时清空小组件日程数据
      try {
        await HomeWidgetService().clearWidgets();
      } catch (e) {
        _logger.w('⚠️ clear HomeWidget failed: $e');
      }

      // 退出登录时清空教务 JWT Token
      try {
        ref.read(ydjwxtAuthServiceProvider).clearToken();
      } catch (e) {
        _logger.w('⚠️ clear Ydjwxt token failed: $e');
      }

      // 退出登录时深度清理 WebView 缓存与 WebStorage 数据
      try {
        await WebViewCacheService.clearCache(
          includeDiskFiles: true,
          clearStorage: true,
        );
      } catch (e) {
        _logger.w('⚠️ Clear WebView cache on logout failed: $e');
      }

      // 退出登录时删除本地头像文件
      try {
        await _deleteLocalAvatars();
      } catch (e) {
        _logger.w('⚠️ Delete avatars failed: $e');
      }
    } finally {
      if (mounted) {
        state = const AuthState.initial();
      }
    }
  }

  /// 删除文档目录下的本地头像缓存（avatar_<uid>.png）。
  Future<void> _deleteLocalAvatars() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      await for (final entity in dir.list()) {
        final name = entity.path.split(Platform.pathSeparator).last;
        if (entity is File &&
            name.startsWith('avatar_') &&
            name.endsWith('.png')) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    } catch (e) {
      _logger.w('⚠️ Delete local avatars on logout failed: $e');
    }
  }

  /// 设置状态为正在登录
  void setAuthenticating() {
    state = const AuthState.authenticating();
  }

  /// 设置状态为已登录并保存凭据 (由 LoginScreen 调用)
  Future<void> login(String username, String password) async {
    try {
      state = state.copyWith(status: AuthStatus.authenticating);
      await _authGateway.login(username, password);

      // 标记为已登录
      state = AuthState.authenticated(username: username).copyWith(
        isInitialized: true,
      );

      // 手动登录成功且未看过当前版本引导时，推一屏推荐向导
      try {
        await _hooks.onManualLoginSuccess?.call(_ref);
      } catch (_) {}

      // 首帧之后再启动非认证业务，登录页可以立即关闭。
      _schedulePostLoginWork(username, includeLibrary: true);
    } catch (e) {
      state = AuthState.error(e.toString());
      rethrow;
    }
  }

  /// 设置状态为已登录
  void setAuthenticated() {
    state = state.copyWith(status: AuthStatus.authenticated);
  }

  /// 设置状态为未登录(带错误信息)
  void setUnauthenticated([String? errorMessage]) {
    state = errorMessage != null
        ? AuthState.error(errorMessage)
        : const AuthState.initial();
  }

  /// 清除错误信息
  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(errorMessage: null);
    }
  }

  /// 进入访客模式 (跳过登录)
  void enterGuestMode() {
    state = state.copyWith(isGuestMode: true);
  }
}
