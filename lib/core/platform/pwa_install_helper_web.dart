import 'dart:js_interop';

import 'package:flutter/material.dart';

enum PwaInstallOutcome {
  accepted,
  dismissed,
  unavailable,
  alreadyInstalled,
}

@JS('chilleastPwa.promptInstall')
external JSPromise<JSString> _promptInstallJs();

Future<PwaInstallOutcome> promptPwaInstall() async {
  try {
    final result = (await _promptInstallJs().toDart).toDart;
    switch (result) {
      case 'accepted':
        return PwaInstallOutcome.accepted;
      case 'dismissed':
        return PwaInstallOutcome.dismissed;
      case 'already_installed':
        return PwaInstallOutcome.alreadyInstalled;
      default:
        return PwaInstallOutcome.unavailable;
    }
  } catch (_) {
    return PwaInstallOutcome.unavailable;
  }
}

Future<void> triggerPwaInstallWithFeedback(BuildContext context) async {
  final outcome = await promptPwaInstall();
  if (!context.mounted) return;
  switch (outcome) {
    case PwaInstallOutcome.accepted:
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已添加到桌面 / 主屏幕')),
      );
      break;
    case PwaInstallOutcome.alreadyInstalled:
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已安装为桌面 / 主屏幕应用')),
      );
      break;
    case PwaInstallOutcome.dismissed:
      break;
    case PwaInstallOutcome.unavailable:
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请在浏览器地址栏右侧或菜单中选择“安装应用 / 添加到主屏幕”'),
          duration: Duration(seconds: 4),
        ),
      );
      break;
  }
}
