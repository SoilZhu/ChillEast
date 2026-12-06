import 'dart:collection';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:logger/logger.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/l10n_extension.dart';
import 'info_portal_theme.dart';

/// Navigation, User-Agent, JSBridge, and URL whitelist helpers for
/// `WebViewDetailScreen`.
class WebViewNavigationHelpers {
  WebViewNavigationHelpers._();

  static const List<String> _domainWhiteList = [
    'hunau.edu.cn',
    'chaoxing.com',
    'learn.chaoxing.com',
    '5read.com',
    'busrise.cn',
    '17wanxiao.com', // 完美校园，用于校内充值/校园卡等业务
    'alipay.com', // 支付宝支付
    'tenpay.com', // 微信支付相关
    '07315555.com', // 校园便民/缴费等第三方平台
    'authorize', // OAuth 授权路径片段
    'login', // 登录路径片段
  ];

  /// 判断目标 URL 是否属于信息门户首页
  /// (`https://portal.hunau.edu.cn/ydd/microService/v2/toApps2`).
  static bool isToApps2Url(String? url) {
    if (url == null || url.isEmpty) return false;
    try {
      final uri = Uri.parse(url);
      final targetUri = Uri.parse(AppConstants.infoPortalUrl);
      final normPath = uri.path.replaceAll(RegExp(r'/+$'), '');
      final normTarget = targetUri.path.replaceAll(RegExp(r'/+$'), '');
      return uri.host == targetUri.host && normPath == normTarget;
    } catch (_) {
      final clean =
          url.split('?').first.split('#').first.replaceAll(RegExp(r'/+$'), '');
      final target = AppConstants.infoPortalUrl
          .split('?')
          .first
          .split('#')
          .first
          .replaceAll(RegExp(r'/+$'), '');
      return clean == target;
    }
  }

  /// 解析目标页面的生效 User-Agent.
  static String resolveUserAgent({String? userAgent, String? url}) {
    if (userAgent != null && userAgent.isNotEmpty) {
      return userAgent;
    }
    final targetUrl = url ?? '';
    if (targetUrl.contains('17wanxiao')) {
      return 'Mozilla/5.0 (Linux; Android 13; Build/TP1A.220624.014; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/121.0.6167.178 Mobile Safari/537.36 Wanxiao/6.0.2';
    }
    if (targetUrl.contains('chaoxing.com') ||
        targetUrl.contains('portal.hunau.edu.cn') ||
        targetUrl.contains('hunau.edu.cn') ||
        targetUrl.contains('zhanyun.org')) {
      return AppConstants.campusCardUA;
    }
    return 'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0.0.0 Mobile Safari/537.36';
  }

  static bool _matchesInfoPortalHint(String url, String title) {
    return url.contains('microService/v2/toApps2') ||
        url.contains('microService2/toApps2') ||
        url.contains('portal.hunau.edu.cn/ydd') ||
        title == '更多小程序' ||
        title == 'More Mini Programs' ||
        title == '更多小程式' ||
        title == '信息门户';
  }

  /// 解析当前页面的有效首页 URL.
  static String? resolveEffectiveHomeUrl({
    String? homeUrl,
    required String url,
    required String title,
  }) {
    if (homeUrl != null && homeUrl.isNotEmpty) {
      return homeUrl;
    }
    if (_matchesInfoPortalHint(url, title)) {
      return AppConstants.infoPortalUrl;
    }
    return null;
  }

  /// 判断当前页面是否处于信息门户上下文（放开外链管制）.
  static bool isInfoPortal({
    required bool allowExternalLinks,
    String? effectiveHomeUrl,
    required String url,
    required String title,
  }) {
    if (allowExternalLinks) return true;
    if (effectiveHomeUrl != null &&
        (effectiveHomeUrl.contains('microService/v2/toApps2') ||
            effectiveHomeUrl.contains('microService2/toApps2') ||
            effectiveHomeUrl.contains('portal.hunau.edu.cn'))) {
      return true;
    }
    return _matchesInfoPortalHint(url, title);
  }

  /// 构建初始注入的 UserScript 列表（Token、UA 伪装、超星桥接与信息门户主题）.
  static UnmodifiableListView<UserScript> buildInitialUserScripts({
    required String? token,
    required String effectiveUserAgent,
  }) {
    return UnmodifiableListView<UserScript>([
      if (token != null)
        UserScript(
          source:
              "try { localStorage.setItem('token', '$token'); sessionStorage.setItem('token', '$token'); } catch(e) {}",
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
      // 🛠️ 深度模拟：重写 navigator.userAgent 与 navigator.appVersion (从校园卡/超星原生环境获取)
      UserScript(
        source: """
          (function() {
            try {
              const customUA = ${jsonEncode(effectiveUserAgent)};
              Object.defineProperty(navigator, 'userAgent', {
                get: function() { return customUA; },
                configurable: true
              });
              Object.defineProperty(navigator, 'appVersion', {
                get: function() { return customUA; },
                configurable: true
              });
            } catch(e) {}
          })();
        """,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      ),
      // 🛠️ 终极修复：基于源码实现的超星标准安卓桥接器
      UserScript(
        source: """
          (function() {
            const url = window.location.href;
            if (!url.includes('chaoxing.com') && !url.includes('hunau.edu.cn') && !url.includes('zhanyun.org')) {
              return;
            }
            console.log("🚀 Injecting Official CX Android Bridge...");
            
            // 1. 定义安卓原生注入对象
            window.androidjsbridge = {
              postNotification: function(name, userInfo) {
                console.log("📥 [Native-Bridge] Incoming: " + name + " -> " + userInfo);
                // 将信息转发给 Flutter 处理器
                window.flutter_inappwebview.callHandler('postNotification', {
                  name: name,
                  userInfo: JSON.parse(userInfo)
                });
              }
            };
            
            // 2. 强制设置设备类型为 android (见 CXJSBridge.js 第 68 行)
            // 循环探测直到 jsBridge 对象被创建
            var probeCount = 0;
            var timer = setInterval(function() {
              if (window.jsBridge) {
                window.jsBridge.setDevice('android');
                console.log("✅ Device set to Android, JSBridge Ready!");
                clearInterval(timer);
              }
              if (++probeCount > 50) clearInterval(timer);
            }, 100);
          })();
        """,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      ),
      // 🛠️ 终极修复：手工注入全功能超星 JSBridge 模拟对象
      UserScript(
        source: """
          (function() {
            const url = window.location.href;
            if (!url.includes('chaoxing.com') && !url.includes('hunau.edu.cn') && !url.includes('zhanyun.org')) {
              return;
            }
            console.log("🚀 Injecting CXJSBridge Mock...");
            window.chaoxing = true;
            window.is_chaoxing = true;
            
            // 定义标准的 CXJSBridge 对象
            var mockBridge = {
              version: '1.2.0',
              // 网页发送脉冲后的确认函数
              onPushNotification: function(id) {
                console.log("🛠️ MockBridge received pulse acknowledge: " + id);
              },
              // 通用的原生调用入口
              callNative: function(method, args, callback) {
                console.log("🛠️ MockBridge calling native: " + method);
                window.flutter_inappwebview.callHandler(method, args).then(function(res) {
                  if (callback) callback(res);
                });
              },
              // 某些页面直接使用这些速记方法
              cx_scan: function(args) {
                window.cx_scan(args);
              }
            };
            
            window.CXJSBridge = mockBridge;
            
            // 补丁：速记方法
            window.cx_scan = function(args) {
              window.flutter_inappwebview.callHandler('cx_scan', args).then(function(res) {
                if(window.cx_scan_callback) window.cx_scan_callback(res.result);
                // 也要尝试回调给可能存在的其它 JS 变量
                if(window.onReceiveResult) window.onReceiveResult(res.result);
              });
            };
            
            window.cx_uploadImage = function(args) {
              window.flutter_inappwebview.callHandler('cx_uploadImage', args);
            };
            
            console.log("✅ CXJSBridge Mock Injected Successfully");
          })();
        """,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      ),
      // 🎨 注入信息门户 (toApps2) Material Design 2 自适应主题与排版脚本
      ...InfoPortalTheme.userScripts,
    ]);
  }

  /// 注册超星 JSBridge 与原生能力回调处理器.
  static void registerJsBridgeHandlers({
    required InAppWebViewController controller,
    required Logger logger,
    required String effectiveUserAgent,
    required Future<String?> Function() onOpenScanner,
    required Future<Map<String, dynamic>?> Function() onPickImage,
  }) {
    // 🛠️ 监听超星标准的 postNotification 调用
    controller.addJavaScriptHandler(
      handlerName: 'postNotification',
      callback: (args) async {
        final data = args[0];
        final String name = data['name'];
        final Map userInfo = data['userInfo'] ?? {};
        logger.i('💡 [JSBridge] Request: $name, data: $userInfo');

        // 1. 处理页面跳转 (CLIENT_OPEN_URL / CLIENT_OPEN_RES)
        String? targetUrl;
        if (name == 'CLIENT_OPEN_URL') {
          targetUrl = userInfo['webUrl']?.toString();
        } else if (name == 'CLIENT_OPEN_RES') {
          final content = userInfo['content'];
          if (content is Map) {
            targetUrl = content['appurl']?.toString();
          }
        }
        if (targetUrl != null && targetUrl.isNotEmpty) {
          final cleanUrl = targetUrl.replaceAll('#INNER', '');
          logger.i('🔗 [JSBridge] Navigating ($name) to: $cleanUrl');
          controller.loadUrl(
            urlRequest: URLRequest(
              url: WebUri(cleanUrl),
              headers: {'User-Agent': effectiveUserAgent},
            ),
          );
          return null;
        }

        // 2. 处理扫一扫指令
        // 1. 标准超星指令名: clientScan / cx_scan
        // 2. 本页面实际指令名 (见日志): CLIENT_BARCODE_SCANNER
        if (name == 'clientScan' ||
            name == 'cx_scan' ||
            name == 'CLIENT_BARCODE_SCANNER') {
          final result = await onOpenScanner();
          if (result != null) {
            final resultsJS = """
              if(window.jsBridge) {
                const dataObj = { 
                  message: '$result', 
                  result: '$result', 
                  barcode: '$result' 
                };
                console.log("📤 [Native-Bridge] Result delivered to web");
                jsBridge.trigger('CLIENT_BARCODE_SCANNER', dataObj);
                jsBridge.trigger('CLIENT_BARCODE_SCANNER_RESULT', dataObj);
              }
              if(window.onReceiveResult) try { window.onReceiveResult('$result'); } catch(e) {}
            """;
            await controller.evaluateJavascript(source: resultsJS);
          }
        } else if (name == 'CLIENT_CHOOSE_IMAGE') {
          // 处理拍照或选择图片
          final isCamera = userInfo['camare'] == '5';
          final picker = ImagePicker();
          final XFile? image = await picker.pickImage(
            source: isCamera ? ImageSource.camera : ImageSource.gallery,
            maxWidth: 1024,
            maxHeight: 1024,
            imageQuality: 80,
          );

          if (image != null) {
            final bytes = await image.readAsBytes();
            final base64Image =
                "data:image/jpeg;base64,${base64.encode(bytes)}";

            final resultsJS = """
              console.log("📤 [Native-Bridge] Image captured, sending to web...");
              if(window.jsBridge) {
                const dataObj = { 
                  message: '$base64Image', 
                  result: true,
                  filePairs: [{ id: '1', filePath: '$base64Image' }] 
                };
                jsBridge.trigger('CLIENT_CHOOSE_IMAGE', dataObj);
              }
            """;
            await controller.evaluateJavascript(source: resultsJS);
          }
        }
        return null;
      },
    );

    // 保留 cx_scan 速记回调 (部分页面可能不走标准 bridge)
    controller.addJavaScriptHandler(
      handlerName: 'cx_scan',
      callback: (args) async {
        final result = await onOpenScanner();
        return {'result': result};
      },
    );

    // 2. 相机/相册功能 (多用于上传证件照等)
    controller.addJavaScriptHandler(
      handlerName: 'cx_uploadImage',
      callback: (args) async {
        logger.i('🖼️ JavaScript calling cx_uploadImage');
        return await onPickImage();
      },
    );

    // 3. 通用通讯 (兼容 legacy 模式)
    controller.addJavaScriptHandler(
      handlerName: 'CXJSBridge',
      callback: (args) {
        logger.i('🔌 CXJSBridge called with: $args');
        return null;
      },
    );
  }

  /// 执行页面加载完成后的自动化脚本（报修移动端重定向、自动点击、OAuth 授权、信息门户主题）.
  static Future<void> runLoadStopAutomation({
    required InAppWebViewController controller,
    required Logger logger,
    required String urlString,
    String? autoClickText,
  }) async {
    // 针对报修系统的特殊处理：强制跳转到手机端页面
    if (urlString.contains('bxpt.hunau.edu.cn/relax') &&
        !urlString.contains('/mobile/') &&
        !urlString.contains('ticket=') &&
        !urlString.contains('cas/login')) {
      logger.i('🔄 Detecting repairs system PC mode, forcing mobile redirect...');
      await controller.evaluateJavascript(
          source: "window.location.href = '/relax/mobile/index.html';");
      return;
    }

    // ✨ 新增：自动化点击逻辑 (如：付款码)
    if (autoClickText != null && urlString.contains('homeCX/openHomePage')) {
      logger.i('🤖 Searching for auto-click element: $autoClickText');
      final js = """
        (function() {
          const text = '$autoClickText';
          const links = Array.from(document.querySelectorAll('a'));
          const target = links.find(a => a.innerText.includes(text));
          if (target) {
            console.log('✅ Found target link, jumping...');
            // 优先直接修改 location 以确保快速响应
            window.location.href = target.getAttribute('href');
          } else {
            console.warn('❌ Target link not found: ' + text);
          }
        })();
      """;
      await controller.evaluateJavascript(source: js);
      return;
    }

    if (urlString.contains('authorize') ||
        urlString.contains('login') ||
        urlString.contains('ticket=')) {
      await controller.evaluateJavascript(source: """
        (function() {
          const keywords = ['授权', '同意', '进入', '确认', 'Continue', 'Authorize', 'Confirm'];
          const btns = Array.from(document.querySelectorAll('button, a, input[type="button"]'));
          const target = btns.find(el => {
            const t = (el.innerText || el.value || '').trim();
            return keywords.some(k => t.includes(k));
          });
          if (target) target.click();
        })();
      """);
    }

    // 针对信息门户 (toApps2) 的二次强化激活 (确保 SPA 渲染完成后即刻触发 MD2 排版)
    if (isToApps2Url(urlString)) {
      await controller.evaluateJavascript(source: InfoPortalTheme.md2Js);
    }
  }

  /// 处理导航拦截：自定义协议（jsbridge/chaoxing/外部 scheme）与域名白名单.
  static Future<NavigationActionPolicy> handleShouldOverrideUrlLoading({
    required InAppWebViewController controller,
    required NavigationAction navigationAction,
    required Logger logger,
    required bool allowExternalLinks,
    required bool isInfoPortal,
    required Future<String?> Function() onOpenScanner,
  }) async {
    final uri = navigationAction.request.url;
    if (uri == null) return NavigationActionPolicy.ALLOW;

    final urlString = uri.toString();
    final scheme = uri.scheme;

    // 1. 处理非 HTTP/HTTPS 协议 (如 weixin://, alipays://, tel:, chaoxing://)
    if (scheme != 'http' && scheme != 'https') {
      // 🛠️ 特殊处理：拦截 jsbridge 协议 (超星 Legacy 模式)
      if (scheme == 'jsbridge' || scheme == 'chaoxing') {
        logger.i('🔗 Intercepting JSBridge pulse: $urlString');

        // 1. 解析 Notification ID (形如 jsbridge://postnotificationwithid-1)
        if (urlString.contains('postnotificationwithid-')) {
          final parts = urlString.split('postnotificationwithid-');
          if (parts.length > 1) {
            final notificationId = parts[1];
            // ⚠️ 关键修复：超星有些版本需要带前缀的 ID 才能触发后续的 prompt
            final callbackIds = [
              "postnotificationwithid-$notificationId",
              "id-$notificationId",
              notificationId
            ];
            for (final cbId in callbackIds) {
              // ⚠️ 穷举所有可能的消息回传函数
              final js = """
                if(window.CXJSBridge) {
                  if(CXJSBridge.onPushNotification) CXJSBridge.onPushNotification('$cbId');
                  if(CXJSBridge._onPushNotification) CXJSBridge._onPushNotification('$cbId');
                  if(CXJSBridge.handleMessageFromNative) {
                     try { CXJSBridge.handleMessageFromNative({notificationId: '$cbId', status: true}); } catch(e) {}
                  }
                }
              """;
              controller.evaluateJavascript(source: js);
            }
          }
        }

        // 2. 拦截并处理 notificationready (握手成功信号)
        if (urlString.contains('notificationready')) {
          logger.i('✅ JSBridge notificationready confirmed');
        }

        // 2. 传统扫描关键字兜底 (有些老页面直接带 scan)
        if (urlString.contains('scan') || urlString.contains('Scanner')) {
          onOpenScanner().then((code) {
            if (code != null) {
              controller.evaluateJavascript(
                  source:
                      "if(window.cx_scan_callback) window.cx_scan_callback('$code');");
            }
          });
        }
        return NavigationActionPolicy.CANCEL;
      }

      logger.i('🚀 Detecting custom scheme: $scheme, trying to launch externally...');
      try {
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      } catch (e) {
        logger.w('⚠️ Failed to launch custom scheme: $urlString');
      }
      return NavigationActionPolicy.CANCEL;
    }

    // 3. 域名白名单控制 (仅限 HTTP/HTTPS)
    // 更多小程序 / 信息门户场景下放开对外链的管制，允许跳转第三方服务
    if (allowExternalLinks || isInfoPortal) {
      return NavigationActionPolicy.ALLOW;
    }

    final isAllowed =
        _domainWhiteList.any((domain) => urlString.contains(domain));
    if (!isAllowed) {
      logger.w('🛑 Blocking unauthorized navigation to: $urlString');
      return NavigationActionPolicy.CANCEL;
    }
    return NavigationActionPolicy.ALLOW;
  }

  /// 打开原生扫码界面.
  static Future<String?> openScanner(BuildContext context) async {
    return context.push<String>('/scanner');
  }

  /// 原生图片选择 (返回文件路径与文件名).
  static Future<Map<String, dynamic>?> pickImage(BuildContext context) async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: Text(context.l10n.takePhoto),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(context.l10n.chooseFromGallery),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source != null) {
      final file = await picker.pickImage(
          source: source, maxWidth: 1024, imageQuality: 80);
      if (file != null) {
        // 这里根据实际 JS 需要返回，通常是回调给 JS 文件的路径或 Base64
        return {
          'path': file.path,
          'name': file.name,
        };
      }
    }
    return null;
  }
}
