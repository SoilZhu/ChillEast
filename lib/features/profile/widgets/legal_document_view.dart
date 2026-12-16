import 'package:flutter/material.dart';
import '../../../core/widgets/simple_webview_screen.dart';

/// 法律文档通用展示页面（内嵌 WebView，用于用户协议与隐私政策）
class LegalDocumentView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return SimpleWebViewScreen(
      title: title,
      url: url,
      webViewBuilder: debugWebViewBuilder,
    );
  }
}
