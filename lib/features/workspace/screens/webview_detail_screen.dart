import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/webview_session_service.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/utils/secure_storage_helper.dart';
import '../services/wanxiao_ble_bridge.dart';
import '../utils/webview_navigation_helpers.dart';
import '../widgets/webview_action_bar.dart';

/// WebView 详情页 - 终极重构版（带小程序胶囊菜单）
class WebViewDetailScreen extends ConsumerStatefulWidget {
  final String title;
  final String url;
  final String? homeUrl;
  final bool showAppBar;
  final bool showWebBack;
  final String? userAgent;
  final String? targetUrl;
  final String? autoClickText;
  final Color? appBarColor;
  final bool allowExternalLinks;
  final bool enableWanxiaoBleBridge;

  const WebViewDetailScreen({
    super.key,
    required this.title,
    required this.url,
    this.homeUrl,
    this.showAppBar = true,
    this.showWebBack = false,
    this.userAgent,
    this.targetUrl,
    this.autoClickText,
    this.appBarColor,
    this.allowExternalLinks = false,
    this.enableWanxiaoBleBridge = false,
  });

  /// 判断目标 URL 是否属于信息门户首页 (https://portal.hunau.edu.cn/ydd/microService/v2/toApps2)
  static bool isToApps2Url(String? url) =>
      WebViewNavigationHelpers.isToApps2Url(url);

  /// 解析目标页面的生效 User-Agent
  /// 当未显式指定 userAgent 时：
  /// - 17wanxiao 页面使用对应 Wanxiao UA
  /// - 包含 chaoxing.com / hunau.edu.cn（包括信息门户 portal.hunau.edu.cn）/ zhanyun.org 统一模拟校园卡/超星原生环境 AppConstants.campusCardUA
  /// - 其余页面使用标准移动端 Chrome UA
  static String resolveUserAgent({String? userAgent, String? url}) =>
      WebViewNavigationHelpers.resolveUserAgent(
        userAgent: userAgent,
        url: url,
      );

  @override
  ConsumerState<WebViewDetailScreen> createState() =>
      _WebViewDetailScreenState();
}

class _WebViewDetailScreenState extends ConsumerState<WebViewDetailScreen> {
  final Logger _logger = Logger();
  InAppWebViewController? _webViewController;
  WanxiaoBleBridge? _wanxiaoBleBridge;
  late final Future<String?> _tokenFuture;
  bool _isLoading = true;
  double _progress = 0;
  String? _errorMessage;
  Timer? _loadTimeoutTimer;
  late String _currentUrl;
  int _webViewGeneration = 0;
  int _renderCrashCount = 0;
  DateTime? _lastRenderCrashAt;

  static const int _loadTimeoutSeconds = 60; // 适当延长 SSO 超时
  static const int _maxAutoRecoverCrashes = 2;

  String get _effectiveUserAgent => WebViewDetailScreen.resolveUserAgent(
        userAgent: widget.userAgent,
        url: widget.url,
      );

  String? get _effectiveHomeUrl =>
      WebViewNavigationHelpers.resolveEffectiveHomeUrl(
        homeUrl: widget.homeUrl,
        url: widget.url,
        title: widget.title,
      );

  bool get _isInfoPortal => WebViewNavigationHelpers.isInfoPortal(
        allowExternalLinks: widget.allowExternalLinks,
        effectiveHomeUrl: _effectiveHomeUrl,
        url: widget.url,
        title: widget.title,
      );

  bool get _shouldShowHomeCapsule {
    final home = _effectiveHomeUrl;
    if (home == null) return false;
    return !WebViewDetailScreen.isToApps2Url(_currentUrl);
  }

  Future<void> _handleBack() async {
    if (_webViewController != null && await _webViewController!.canGoBack()) {
      _webViewController!.goBack();
    } else {
      final home = _effectiveHomeUrl;
      if (home != null && !WebViewDetailScreen.isToApps2Url(_currentUrl)) {
        _handleHome();
      } else {
        if (mounted) Navigator.pop(context);
      }
    }
  }

  void _handleHome() {
    final home = _effectiveHomeUrl ?? AppConstants.infoPortalUrl;
    final controller = _webViewController;
    if (controller == null) {
      _renderCrashCount = 0;
      setState(() {
        _currentUrl = home;
        _errorMessage = null;
        _isLoading = true;
        _progress = 0;
        _webViewGeneration++;
      });
      _startLoadTimeout();
      return;
    }
    controller.loadUrl(
      urlRequest: URLRequest(
        url: WebUri(home),
        headers: {'User-Agent': _effectiveUserAgent},
      ),
    );
  }

  void _handleReload() {
    _renderCrashCount = 0;
    final controller = _webViewController;
    setState(() {
      _errorMessage = null;
      _isLoading = true;
      _progress = 0;
      if (controller == null) {
        _webViewGeneration++;
      }
    });
    _startLoadTimeout();
    controller?.reload();
  }

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.url;
    _tokenFuture = ref.read(secureStorageHelperProvider).getToken();
    _startLoadTimeout();
  }

  void _recoverFromRenderProcessTermination(String reason) {
    _logger.e('💥 [WebView] Render process terminated ($reason), recovering...');
    _cancelLoadTimeout();
    _webViewController = null;
    if (!mounted) return;

    final now = DateTime.now();
    if (_lastRenderCrashAt != null &&
        now.difference(_lastRenderCrashAt!) < const Duration(seconds: 15)) {
      _renderCrashCount++;
    } else {
      _renderCrashCount = 1;
    }
    _lastRenderCrashAt = now;

    if (_renderCrashCount > _maxAutoRecoverCrashes) {
      setState(() {
        _isLoading = false;
        _progress = 0;
        _errorMessage = context.l10n.loadTimeoutCampusNetworkSlow;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _progress = 0;
      _webViewGeneration++;
    });
    _startLoadTimeout();
  }

  void _startLoadTimeout() {
    _loadTimeoutTimer?.cancel();
    _loadTimeoutTimer = Timer(const Duration(seconds: _loadTimeoutSeconds), () {
      if (_isLoading && mounted) {
        setState(() {
          _errorMessage = context.l10n.loadTimeoutCampusNetworkSlow;
          _isLoading = false;
        });
      }
    });
  }

  void _cancelLoadTimeout() {
    _loadTimeoutTimer?.cancel();
    _loadTimeoutTimer = null;
  }

  Future<String?> _openScanner() =>
      WebViewNavigationHelpers.openScanner(context);

  Future<Map<String, dynamic>?> _pickImage() =>
      WebViewNavigationHelpers.pickImage(context);

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.appBarColor ?? Colors.white;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: widget.showAppBar
          ? WebViewAppBar(
              backgroundColor: bgColor,
              shouldShowHomeCapsule: _shouldShowHomeCapsule,
              showWebBack: widget.showWebBack,
              onBack: _handleBack,
              onHome: _handleHome,
              onReload: _handleReload,
              onClose: () => Navigator.pop(context),
            )
          : null,
      body: Column(
        children: [
          // 填充状态栏
          if (!widget.showAppBar)
            Container(
              height: MediaQuery.of(context).padding.top,
              color: bgColor,
            ),
          Expanded(
            child: PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, result) async {
                if (didPop) return;
                await _handleBack();
              },
              child: FutureBuilder<String?>(
                future: _tokenFuture,
                builder: (context, snapshot) {
                  final isTokenReady =
                      snapshot.connectionState == ConnectionState.done;
                  final token = snapshot.data;

                  return Stack(
                    children: [
                      // WebView 主体（等待 token 就绪后再挂载，避免重复构建）
                      if (isTokenReady)
                        Padding(
                          padding: EdgeInsets.zero,
                          child: _buildWebView(token),
                        ),

                      // 进度条 (未完成时持续显示)
                      if (_isLoading || (_progress > 0 && _progress < 1.0))
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: LinearProgressIndicator(
                            value: _progress > 0 ? _progress : null,
                            backgroundColor: Colors.transparent,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Theme.of(context).primaryColor,
                            ),
                          ),
                        ),

                      // 3. 全屏加载占位层 (当 _isLoading 为 true 时始终挡住 WebView)
                      if (_isLoading)
                        Container(
                          color: Colors.white,
                          child:
                              const Center(child: CircularProgressIndicator()),
                        ),

                      if (_errorMessage != null)
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(_errorMessage!),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: _handleReload,
                                child: Text(context.l10n.retry),
                              ),
                            ],
                          ),
                        ),

                      // 浮动「返回 | 首页」与功能胶囊 (仅在没有 AppBar 时显示)
                      if (!widget.showAppBar)
                        Positioned.fill(
                          child: WebViewFloatingCapsules(
                            shouldShowHomeCapsule: _shouldShowHomeCapsule,
                            showWebBack: widget.showWebBack,
                            onBack: _handleBack,
                            onHome: _handleHome,
                            onReload: _handleReload,
                            onClose: () => Navigator.pop(context),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebView(String? token) {
    final initialUrl = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
    return InAppWebView(
      key: ValueKey(_webViewGeneration),
      initialUserScripts: UnmodifiableListView<UserScript>([
        ...WebViewNavigationHelpers.buildInitialUserScripts(
          token: token,
          effectiveUserAgent: _effectiveUserAgent,
        ),
        if (widget.enableWanxiaoBleBridge) WanxiaoBleBridge.buildUserScript(),
      ]),
      initialSettings: InAppWebViewSettings(
        useHybridComposition: true,
        mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
        useShouldOverrideUrlLoading: true,
        thirdPartyCookiesEnabled: true,
        mediaPlaybackRequiresUserGesture: false,
        javaScriptCanOpenWindowsAutomatically: true,
        supportZoom: true,
        builtInZoomControls: true,
        displayZoomControls: false,
        userAgent: _effectiveUserAgent,
        allowsInlineMediaPlayback: true,
        cacheEnabled: true,
        cacheMode: CacheMode.LOAD_DEFAULT,
        loadWithOverviewMode: true,
        allowFileAccessFromFileURLs: true,
        allowUniversalAccessFromFileURLs: true,
        minimumFontSize: 10,
        defaultFixedFontSize: 16,
      ),
      onWebViewCreated: (controller) async {
        _webViewController = controller;
        _logger.i('🌐 Starting WebView for: ${widget.title}');

        WebViewNavigationHelpers.registerJsBridgeHandlers(
          controller: controller,
          logger: _logger,
          effectiveUserAgent: _effectiveUserAgent,
          onOpenScanner: _openScanner,
          onPickImage: _pickImage,
        );

        if (widget.enableWanxiaoBleBridge) {
          _wanxiaoBleBridge?.dispose();
          _wanxiaoBleBridge = WanxiaoBleBridge(
            controller: controller,
            logger: _logger,
            onClose: () {
              if (mounted) Navigator.pop(context);
            },
          )..register();
        }

        if (initialUrl.isNotEmpty) {
          final webViewSession = ref.read(webViewSessionServiceProvider);
          await webViewSession.prepareSessionForUrl(initialUrl);
          if (!mounted) return;
          await controller.loadUrl(
            urlRequest: URLRequest(
              url: WebUri(initialUrl),
              headers: {'User-Agent': _effectiveUserAgent},
            ),
          );

          // 全量多域名 Cookie 同步移至后台异步执行，不阻塞页面首屏渲染
          unawaited(webViewSession.syncSessionFromWebView());
        }
      },
      onLoadStart: (controller, url) {
        if (!mounted) return;
        setState(() {
          _isLoading = true;
          _errorMessage = null;
          _progress = 0;
          if (url != null) _currentUrl = url.toString();
        });
        _startLoadTimeout();
        _logger.d('🛫 Loading: $url');
      },
      onLoadStop: (controller, url) async {
        _cancelLoadTimeout();
        if (!mounted) return;

        final urlString = url?.toString() ?? '';
        if (urlString.isNotEmpty && urlString != _currentUrl) {
          setState(() {
            _currentUrl = urlString;
          });
        }

        // 如果设置了目标 URL，只有到达目标后才关闭加载动画
        if (widget.targetUrl != null) {
          if (urlString.contains(widget.targetUrl!)) {
            setState(() => _isLoading = false);
          }
        } else {
          setState(() => _isLoading = false);
        }

        await WebViewNavigationHelpers.runLoadStopAutomation(
          controller: controller,
          logger: _logger,
          urlString: urlString,
          autoClickText: widget.autoClickText,
        );
      },
      onProgressChanged: (controller, progress) {
        if (!mounted) return;
        setState(() {
          _progress = progress / 100;
          if (widget.targetUrl == null && progress >= 70) {
            _isLoading = false;
          }
        });
      },
      onUpdateVisitedHistory: (controller, url, isReload) {
        if (url != null && mounted) {
          final urlString = url.toString();
          if (urlString.isNotEmpty && urlString != _currentUrl) {
            setState(() {
              _currentUrl = urlString;
            });
          }
        }
      },
      onReceivedError: (controller, request, error) {
        final url = request.url.toString();
        if (url.startsWith('http')) {
          _logger.e('❌ [WebView-Error] ${error.description}');
        }
        final isMainFrame = request.isForMainFrame ?? false;
        final isCancelled = error.type == WebResourceErrorType.CANCELLED ||
            error.description.contains('ERR_ABORTED');
        if (isMainFrame && !isCancelled && mounted) {
          _cancelLoadTimeout();
          setState(() {
            _isLoading = false;
            _errorMessage = error.description.isNotEmpty
                ? error.description
                : context.l10n.loadTimeoutCampusNetworkSlow;
          });
        }
      },
      onRenderProcessGone: (controller, detail) {
        _recoverFromRenderProcessTermination(
          'didCrash=${detail.didCrash}',
        );
      },
      onWebContentProcessDidTerminate: (controller) {
        _recoverFromRenderProcessTermination('iOS WebContentProcessDidTerminate');
      },
      onJsPrompt: (controller, jsPromptRequest) async {
        // 🛠️ 核心修复：拦截超星 JSBridge 的消息通讯 (通过 prompt)
        final message = jsPromptRequest.message;
        _logger.i('💬 JS Prompt caught: $message');

        if (message != null &&
            (message.contains('cx_scan') || message.contains('Scanner'))) {
          final code = await _openScanner();
          return JsPromptResponse(
            handledByClient: true,
            value: code,
          );
        }

        return JsPromptResponse(handledByClient: false);
      },
      onConsoleMessage: (controller, consoleMessage) {
        _logger.d('📢 [Web-Console] ${consoleMessage.message}');
      },
      onPermissionRequest: (controller, request) async {
        _logger.i('📸 WebView requesting permissions: ${request.resources}');
        return PermissionResponse(
          resources: request.resources,
          action: PermissionResponseAction.GRANT,
        );
      },
      onGeolocationPermissionsShowPrompt: (controller, origin) async {
        _logger.i('📍 WebView requesting geolocation permission for: $origin');
        return GeolocationPermissionShowPromptResponse(
          origin: origin,
          allow: true,
          retain: true,
        );
      },
      onCreateWindow: (controller, createWindowAction) async {
        _logger.i('🪟 New window request: ${createWindowAction.request.url}');
        if (createWindowAction.request.url != null) {
          await controller.loadUrl(urlRequest: createWindowAction.request);
        }
        return false;
      },
      shouldOverrideUrlLoading: (controller, navigationAction) =>
          WebViewNavigationHelpers.handleShouldOverrideUrlLoading(
        controller: controller,
        navigationAction: navigationAction,
        logger: _logger,
        allowExternalLinks: widget.allowExternalLinks,
        isInfoPortal: _isInfoPortal,
        onOpenScanner: _openScanner,
      ),
    );
  }

  @override
  void dispose() {
    _cancelLoadTimeout();
    _wanxiaoBleBridge?.dispose();
    _wanxiaoBleBridge = null;
    _webViewController = null;
    super.dispose();
  }
}
