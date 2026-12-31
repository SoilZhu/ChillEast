import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mcp/models/mcp_tool.dart';
import '../../../features/cloudisk/services/cloud_backup_manager.dart';
import '../../../features/timetable/providers/timetable_settings_provider.dart';
import '../../../features/timetable/providers/timetable_status_provider.dart';

/// MCP Tool: 立即同步数据（课表刷新 / 云端备份同步）(sync_data)
class SyncTool {
  static const String toolName = 'sync_data';

  static McpTool create({required Ref ref}) {
    return McpTool(
      name: toolName,
      description: '手动触发一次数据同步操作。\n'
          '支持目标 target：\n'
          '- cloud_backup：立即将本地配置与数据同步到云盘备份；\n'
          '- timetable：立即刷新本地课表状态并重排上课提醒。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'target': {
            'type': 'string',
            'enum': ['cloud_backup', 'timetable'],
            'description': '同步目标：cloud_backup(云端备份) 或 timetable(课表刷新)。',
          },
        },
        'required': ['target'],
      },
      handler: (arguments) async {
        final target =
            arguments['target']?.toString().trim().toLowerCase() ?? '';
        try {
          if (target == 'cloud_backup') {
            final ok =
                await ref.read(cloudBackupManagerProvider).syncNow(force: true);
            if (!ok) {
              return McpToolResult.error('云端备份同步未成功，请确认已登录并开启云备份或检查网络');
            }
            return McpToolResult.json({
              'success': true,
              'target': 'cloud_backup',
              'message': '已完成云端备份同步',
            });
          }

          if (target == 'timetable') {
            await ref.read(timetableStatusProvider.notifier).refresh();
            await ref.read(timetableRescheduleNotificationsProvider)?.call();
            return McpToolResult.json({
              'success': true,
              'target': 'timetable',
              'message': '已刷新本地课表状态并重排上课提醒',
            });
          }

          return McpToolResult.error(
            '未知的同步目标 target: "$target"，请使用 "cloud_backup" 或 "timetable"',
          );
        } catch (e) {
          return McpToolResult.error('同步失败: $e');
        }
      },
    );
  }
}
