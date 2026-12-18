import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/campus_proxy_provider.dart';

/// 校内网络代理设置（自动 / 直连 / WebVPN）
class CampusProxySettingsScreen extends ConsumerWidget {
  const CampusProxySettingsScreen({super.key});

  static String labelForMode(CampusProxyMode mode) {
    switch (mode) {
      case CampusProxyMode.auto:
        return '自动';
      case CampusProxyMode.direct:
        return '直连';
      case CampusProxyMode.webvpn:
        return 'WebVPN';
    }
  }

  static String descriptionForMode(CampusProxyMode mode) {
    switch (mode) {
      case CampusProxyMode.auto:
        return '校内直接连，校外连不上时自动切 WebVPN（推荐）';
      case CampusProxyMode.direct:
        return '始终直接访问，不走 WebVPN，适合在校园网内使用';
      case CampusProxyMode.webvpn:
        return '校外始终通过学校 WebVPN 访问校内服务';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentMode = ref.watch(campusProxyModeProvider);
    final primaryColor = Theme.of(context).primaryColor;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('校内网络代理'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: isDark ? Colors.white : const Color(0xFF202124),
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          for (final mode in CampusProxyMode.values)
            ListTile(
              title: Text(
                labelForMode(mode),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: currentMode == mode
                      ? FontWeight.w600
                      : FontWeight.normal,
                  color: currentMode == mode
                      ? primaryColor
                      : (isDark ? Colors.white : const Color(0xFF202124)),
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  descriptionForMode(mode),
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white60 : const Color(0xFF5F6368),
                  ),
                ),
              ),
              trailing: currentMode == mode
                  ? Icon(Icons.check_rounded, color: primaryColor)
                  : null,
              onTap: () {
                ref.read(campusProxyModeProvider.notifier).setMode(mode);
              },
            ),
        ],
      ),
    );
  }
}
