import 'dart:io' as io;

import 'package:ChillEast/core/network/cookie_manager.dart';
import 'package:ChillEast/core/services/analytics_service.dart';
import 'package:ChillEast/core/state/auth_state.dart';
import 'package:ChillEast/core/state/session_lifecycle_registry.dart';
import 'package:ChillEast/core/utils/secure_storage_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' as webview;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBrowserPlatform extends webview.InAppWebViewPlatform {
  @override
  webview.PlatformCookieManager createPlatformCookieManager(
          webview.PlatformCookieManagerCreationParams params) =>
      _FakeCookieManager();
}

class _FakeCookieManager extends webview.PlatformCookieManager {
  _FakeCookieManager()
      : super.implementation(const webview.PlatformCookieManagerCreationParams());

  @override
  Future<bool> deleteAllCookies() async => true;
}

class _SpyAuthGateway implements SessionAuthGateway {
  bool validPersistedSession = false;
  int loginCalls = 0;
  int logoutCalls = 0;
  int silentLoginCalls = 0;
  int fetchUserInfoCalls = 0;
  String? lastUsername;
  String? lastPassword;

  @override
  Future<bool> hasValidPersistedSession() async => validPersistedSession;

  @override
  Future<void> silentLogin({String? username, String? password}) async {
    silentLoginCalls++;
    lastUsername = username;
    lastPassword = password;
  }

  @override
  Future<Map<String, String?>> fetchFullUserInfo() async {
    fetchUserInfoCalls++;
    return {
      'username': lastUsername ?? '20240001',
      'realName': '测试同学',
      'uid': 'uid-1',
      'avatarUrl': null,
    };
  }

  @override
  Future<void> login(String username, String password) async {
    loginCalls++;
    lastUsername = username;
    lastPassword = password;
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late io.Directory tempDir;

  setUpAll(() async {
    tempDir = await io.Directory.systemTemp.createTemp('session-lifecycle-test-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => tempDir.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('dexterous.com/flutter/local_notifications'),
            (call) async => true);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    webview.InAppWebViewPlatform.instance = _FakeBrowserPlatform();
    await AppCookieManager().initialize();
  });

  tearDown(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDownAll(() async {
    await tempDir.delete(recursive: true);
  });

  test('sessionLifecycleHooksProvider defaults to safe no-op hooks', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final hooks = container.read(sessionLifecycleHooksProvider);
    final gateway = container.read(Provider((ref) => hooks.resolveAuthGateway(ref)));
    expect(await gateway.hasValidPersistedSession(), isFalse);
    expect(await gateway.fetchFullUserInfo(), isEmpty);
    await gateway.login('u', 'p');
    await gateway.silentLogin(username: 'u', password: 'p');
    await gateway.logout();
  });

  test('AuthNotifier works safely without bootstrap configured', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(authStateProvider.notifier);
    await container.read(authStateProvider.notifier).checkAuthStatus();
    expect(container.read(authStateProvider).status, AuthStatus.unauthenticated);
    expect(container.read(authStateProvider).isInitialized, isTrue);

    await notifier.logout();
    expect(container.read(authStateProvider).status, AuthStatus.unauthenticated);
  });

  test('AuthNotifier delegates login, post-login hooks, and isolated logout cleanup', () async {
    final gateway = _SpyAuthGateway();
    var manualLoginHookCalled = 0;
    final cleanupOrder = <String>[];

    final container = ProviderContainer(
      overrides: [
        sessionLifecycleHooksProvider.overrideWithValue(
          SessionLifecycleHooks(
            authGatewayFactory: (_) => gateway,
            onManualLoginSuccess: (_) async {
              manualLoginHookCalled++;
            },
            logoutCleanupTasks: [
              SessionCleanupTask(
                name: 'failing-task',
                run: (_) async {
                  cleanupOrder.add('failing');
                  throw StateError('boom');
                },
              ),
              SessionCleanupTask(
                name: 'second-task',
                run: (_) async {
                  cleanupOrder.add('second');
                },
              ),
            ],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(authStateProvider.notifier);
    await notifier.login('20240001', 'secret');

    expect(gateway.loginCalls, 1);
    expect(gateway.lastUsername, '20240001');
    expect(manualLoginHookCalled, 1);
    expect(container.read(authStateProvider).status, AuthStatus.authenticated);

    await notifier.logout();
    expect(gateway.logoutCalls, 1);
    expect(cleanupOrder, ['failing', 'second']);
    expect(container.read(authStateProvider), const AuthState.initial());
  });

  test('AuthNotifier checkAuthStatus reuses valid session via injected gateway', () async {
    await SecureStorageHelper().saveUsername('20240002');
    await SecureStorageHelper().savePassword('secret');
    final gateway = _SpyAuthGateway()..validPersistedSession = true;

    final container = ProviderContainer(
      overrides: [
        sessionLifecycleHooksProvider.overrideWithValue(
          SessionLifecycleHooks(authGatewayFactory: (_) => gateway),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(authStateProvider.notifier);
    await notifier.checkAuthStatus();

    expect(gateway.silentLoginCalls, 0);
    expect(container.read(authStateProvider).status, AuthStatus.authenticated);
    expect(container.read(authStateProvider).username, '20240002');
    expect(await AnalyticsService.hasPrivacyConsent(), isTrue);
  });

  test('AuthNotifier checkAuthStatus does not grant privacy consent without credentials', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(authStateProvider.notifier);
    await notifier.checkAuthStatus();

    expect(container.read(authStateProvider).status, AuthStatus.unauthenticated);
    expect(await AnalyticsService.hasPrivacyConsent(), isFalse);
  });
}
