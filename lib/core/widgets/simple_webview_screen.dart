import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/l10n_extension.dart';

/// 通用轻量内嵌 WebView 页面（标准 AppBar + 返回/刷新/进度条/错误重试）。
///
/// 适用于用户协议、隐私政策、重置密码、路线图预览等独立网页或图片链接。
class SimpleWebViewScreen extends StatefulWidget {
  final String title;
  final String url;
  final bool isImage;

  /// 测试时用于替换原生 InAppWebView 的构建器。
  @visibleForTesting
  static Widget Function(BuildContext context, String url)? debugWebViewBuilder;

  const SimpleWebViewScreen({
    super.key,
    required this.title,
    required this.url,
    this.isImage = false,
    this.webViewBuilder,
  });

  /// 实例级测试构建器（供包装组件透传测试桩）。
  @visibleForTesting
  final Widget Function(BuildContext context, String url)? webViewBuilder;

  @override
  State<SimpleWebViewScreen> createState() => _SimpleWebViewScreenState();
}

class _SimpleWebViewScreenState extends State<SimpleWebViewScreen> {
  InAppWebViewController? _controller;
  double _progress = 0;
  bool _hasError = false;

  Uri get _initialUri => Uri.parse(widget.url);

  Future<void> _reload() async {
    setState(() {
      _hasError = false;
      _progress = 0;
    });
    if (_controller != null) {
      if (widget.isImage) {
        await _controller!.loadData(
          data: _buildImageHtml(),
          baseUrl: WebUri(_initialUri.origin),
        );
      } else {
        await _controller!.loadUrl(
          urlRequest: URLRequest(url: WebUri(widget.url)),
        );
      }
    }
  }

  String _buildImageHtml() {
    final escapedUrl = const HtmlEscape().convert(widget.url);
    final escapedTitle = const HtmlEscape().convert(widget.title);
    final escapedFail = const HtmlEscape().convert(context.l10n.loadFailed);
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <style>
    html, body {
      margin: 0;
      padding: 0;
      width: 100%;
      height: 100%;
      overflow: hidden;
      background-color: transparent;
      touch-action: none;
      user-select: none;
      -webkit-user-select: none;
    }
    #stage {
      width: 100%;
      height: 100%;
      display: flex;
      align-items: center;
      justify-content: center;
      overflow: hidden;
      touch-action: none;
    }
    #target {
      display: block;
      max-width: 100%;
      max-height: 100%;
      width: auto;
      height: auto;
      object-fit: contain;
      transform-origin: center center;
      will-change: transform;
      -webkit-user-drag: none;
    }
    #err {
      display: none;
      color: #555;
      font-family: sans-serif;
      font-size: 15px;
      text-align: center;
      padding: 24px;
    }
  </style>
</head>
<body>
  <div id="stage">
    <img id="target" src="$escapedUrl" alt="$escapedTitle" onerror="this.style.display='none';document.getElementById('err').style.display='block';" />
    <div id="err">$escapedFail</div>
  </div>
  <script>
    (function () {
      var stage = document.getElementById('stage');
      var img = document.getElementById('target');
      var minScale = 0.8, maxScale = 6.0, defaultScale = 0.8;
      var scale = defaultScale, tx = 0, ty = 0;
      var dragging = false, startX = 0, startY = 0, startTx = 0, startTy = 0;
      var pinching = false, pinchDist = 0, pinchScale = defaultScale;
      var lastTap = 0;

      function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
      function clampPan() {
        var sw = stage.clientWidth, sh = stage.clientHeight;
        var iw = img.offsetWidth * scale, ih = img.offsetHeight * scale;
        var maxTx = iw > sw ? (iw - sw) / 2 + 24 : 0;
        var maxTy = ih > sh ? (ih - sh) / 2 + 32 : 0;
        tx = clamp(tx, -maxTx, maxTx);
        ty = clamp(ty, -maxTy, maxTy);
      }
      function apply() {
        clampPan();
        img.style.transform = 'translate3d(' + tx + 'px,' + ty + 'px,0) scale(' + scale + ')';
      }
      function dist(t1, t2) {
        var dx = t1.clientX - t2.clientX, dy = t1.clientY - t2.clientY;
        return Math.hypot(dx, dy);
      }

      img.addEventListener('load', apply);
      window.addEventListener('resize', apply);
      apply();

      stage.addEventListener('touchstart', function (e) {
        if (e.touches.length === 2) {
          pinching = true; dragging = false;
          pinchDist = dist(e.touches[0], e.touches[1]);
          pinchScale = scale;
        } else if (e.touches.length === 1) {
          var now = Date.now();
          if (now - lastTap < 280) {
            if (scale > 1.2) { scale = defaultScale; tx = 0; ty = 0; }
            else { scale = 2.5; }
            apply();
            lastTap = 0;
            return;
          }
          lastTap = now;
          dragging = true; pinching = false;
          startX = e.touches[0].clientX; startY = e.touches[0].clientY;
          startTx = tx; startTy = ty;
        }
      }, { passive: false });

      stage.addEventListener('touchmove', function (e) {
        e.preventDefault();
        if (pinching && e.touches.length === 2 && pinchDist > 0) {
          scale = clamp(pinchScale * (dist(e.touches[0], e.touches[1]) / pinchDist), minScale, maxScale);
          apply();
        } else if (dragging && e.touches.length === 1) {
          tx = startTx + (e.touches[0].clientX - startX);
          ty = startTy + (e.touches[0].clientY - startY);
          apply();
        }
      }, { passive: false });

      stage.addEventListener('touchend', function (e) {
        if (e.touches.length < 2) pinching = false;
        if (e.touches.length === 0) dragging = false;
      });

      stage.addEventListener('wheel', function (e) {
        e.preventDefault();
        var factor = e.deltaY < 0 ? 1.15 : 0.87;
        scale = clamp(scale * factor, minScale, maxScale);
        apply();
      }, { passive: false });

      stage.addEventListener('mousedown', function (e) {
        dragging = true;
        startX = e.clientX; startY = e.clientY;
        startTx = tx; startTy = ty;
      });
      window.addEventListener('mousemove', function (e) {
        if (!dragging) return;
        tx = startTx + (e.clientX - startX);
        ty = startTy + (e.clientY - startY);
        apply();
      });
      window.addEventListener('mouseup', function () { dragging = false; });
    })();
  </script>
</body>
</html>
''';
  }

  Future<NavigationActionPolicy> _handleShouldOverrideUrlLoading(
    InAppWebViewController controller,
    NavigationAction navigationAction,
  ) async {
    final webUri = navigationAction.request.url;
    if (webUri == null) return NavigationActionPolicy.ALLOW;

    final uri = Uri.tryParse(webUri.toString());
    if (uri == null) return NavigationActionPolicy.ALLOW;

    // 同域 http/https 页面在当前 WebView 内打开，其余（mailto / 外链）交由系统处理
    final isSameHostHttp = (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host == _initialUri.host;
    if (isSameHostHttp) {
      return NavigationActionPolicy.ALLOW;
    }

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return NavigationActionPolicy.CANCEL;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foregroundColor = isDark ? Colors.white : Colors.black87;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_controller != null && await _controller!.canGoBack()) {
          await _controller!.goBack();
          return;
        }
        if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(
            widget.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          elevation: 0,
          centerTitle: false,
          iconTheme: IconThemeData(color: foregroundColor),
          titleTextStyle: TextStyle(
            color: foregroundColor,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: context.l10n.retry,
              onPressed: _reload,
            ),
          ],
        ),
        body: Stack(
          children: [
            if (_hasError)
              _buildErrorView(isDark)
            else
              _buildWebView(context),
            if (!_hasError && _progress > 0 && _progress < 1.0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 2,
                  backgroundColor: Colors.transparent,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildWebView(BuildContext context) {
    final testBuilder =
        widget.webViewBuilder ?? SimpleWebViewScreen.debugWebViewBuilder;
    if (testBuilder != null) {
      return testBuilder(context, widget.url);
    }

    return InAppWebView(
      initialUrlRequest:
          widget.isImage ? null : URLRequest(url: WebUri(widget.url)),
      initialData: widget.isImage
          ? InAppWebViewInitialData(
              data: _buildImageHtml(),
              baseUrl: WebUri(_initialUri.origin),
            )
          : null,
      initialSettings: InAppWebViewSettings(
        transparentBackground: true,
        useShouldOverrideUrlLoading: true,
        supportZoom: true,
        builtInZoomControls: true,
        displayZoomControls: false,
        useWideViewPort: true,
        loadWithOverviewMode: true,
      ),
      onWebViewCreated: (controller) {
        _controller = controller;
      },
      onLoadStart: (controller, url) {
        if (!mounted) return;
        setState(() {
          _hasError = false;
          _progress = 0.05;
        });
      },
      onProgressChanged: (controller, progress) {
        if (!mounted) return;
        setState(() {
          _progress = progress / 100;
        });
      },
      onLoadStop: (controller, url) {
        if (!mounted) return;
        setState(() {
          _progress = 1.0;
        });
      },
      onReceivedError: (controller, request, error) {
        if (request.isForMainFrame != true || !mounted) return;
        setState(() {
          _hasError = true;
          _progress = 1.0;
        });
      },
      onReceivedHttpError: (controller, request, errorResponse) {
        if (request.isForMainFrame != true || !mounted) return;
        final statusCode = errorResponse.statusCode ?? 0;
        if (statusCode >= 400) {
          setState(() {
            _hasError = true;
            _progress = 1.0;
          });
        }
      },
      shouldOverrideUrlLoading: _handleShouldOverrideUrlLoading,
    );
  }

  Widget _buildErrorView(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size: 48,
              color: isDark ? Colors.grey[500] : Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              context.l10n.loadFailed,
              style: TextStyle(
                fontSize: 15,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(context.l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
}
