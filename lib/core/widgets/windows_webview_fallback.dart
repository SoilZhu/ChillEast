import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Windows 上 `flutter_inappwebview` 的内嵌 WebView 不稳定（会触发
/// 0xc0000005 崩溃），所以统一降级为“用系统浏览器打开”。
class WindowsWebViewFallback extends StatelessWidget {
  final String title;
  final String url;

  const WindowsWebViewFallback({
    super.key,
    required this.title,
    required this.url,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.public, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              const Text(
                'Windows 版暂不支持内嵌网页，\n将使用系统浏览器打开。',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () async {
                  final uri = Uri.tryParse(url);
                  if (uri != null) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                icon: const Icon(Icons.open_in_new),
                label: const Text('用浏览器打开'),
              ),
              const SizedBox(height: 8),
              SelectableText(
                url,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
