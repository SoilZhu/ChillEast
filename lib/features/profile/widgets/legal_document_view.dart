import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/utils/l10n_extension.dart';

/// 法律文档通用展示页面（内嵌 WebView，用于用户协议与隐私政策）
class LegalDocumentView extends StatefulWidget {
  final String title;
  final String url;

  /// 测试时用于替换原生 InAppWebView 的构建器
  @visibleForTesting
  static Widget Function(BuildContext context, String url)? debugWebViewBuilder;

  const LegalDocumentView({
    super.key,
    required this.title,
    required this.url,
  });

  @override
  State<LegalDocumentView> createState() => _LegalDocumentViewState();
}

class _LegalDocumentViewState extends State<LegalDocumentView> {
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
      await _controller!.loadUrl(
        urlRequest: URLRequest(url: WebUri(widget.url)),
      );
    }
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
    final testBuilder = LegalDocumentView.debugWebViewBuilder;
    if (testBuilder != null) {
      return testBuilder(context, widget.url);
    }

    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(widget.url)),
      initialSettings: InAppWebViewSettings(
        transparentBackground: true,
        useShouldOverrideUrlLoading: true,
        supportZoom: true,
        builtInZoomControls: true,
        displayZoomControls: false,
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
