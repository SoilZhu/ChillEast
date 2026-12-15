import '../../../core/mcp/models/mcp_tool.dart';
import '../../../features/workspace/services/hot_water_service.dart';

/// MCP Tool: 宿舍热水记录查询与阀门控制 (manage_hot_water)
class HotWaterTool {
  static const String toolName = 'manage_hot_water';

  static McpTool create({
    required HotWaterService service,
  }) {
    return McpTool(
      name: toolName,
      description:
          '查询宿舍热水使用记录、常用设备码，或开启/关闭指定设备的热水阀。'
          '【重要·确认原则】：执行 start(开启热水) 或 stop(关闭热水) 时，首次调用必须保持 confirmed=false 返回预览信息向用户确认，征得明确同意后再传 confirmed=true 执行。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'action': {
            'type': 'string',
            'enum': ['query_records', 'get_devices', 'start', 'stop'],
            'description':
                '操作类型：query_records(查询最近用水记录, 默认), get_devices(查询已保存的常用设备码), start(开启热水阀), stop(关闭热水阀)。',
            'default': 'query_records',
          },
          'poscode': {
            'type': 'string',
            'description':
                '热水设备编号（poscode）。start/stop 时若未传入，将自动尝试使用上次保存的设备编号。',
          },
          'limit': {
            'type': 'integer',
            'description': 'query_records 返回的最大条数，默认 10。',
            'default': 10,
          },
          'confirmed': {
            'type': 'boolean',
            'description':
                '是否已获得用户明确确认。start/stop 首次调用请保持 false，确认后再传 true。',
            'default': false,
          },
        },
      },
      handler: (arguments) async {
        final action =
            (arguments['action'] as String?)?.trim() ?? 'query_records';

        if (action == 'get_devices') {
          try {
            final last = await service.loadSavedPoscode();
            final history = await service.loadPoscodeHistory();
            return McpToolResult.json({
              'success': true,
              'lastPoscode': last,
              'history': history,
            });
          } catch (e) {
            return McpToolResult.error('获取常用热水设备码失败: $e');
          }
        }

        if (action == 'query_records') {
          final rawLimit = (arguments['limit'] as num?)?.toInt() ?? 10;
          final limit = rawLimit.clamp(1, 50);
          try {
            final records = await service.getRecords();
            final sliced = records.take(limit).toList();
            return McpToolResult.json({
              'success': true,
              'total': records.length,
              'count': sliced.length,
              'records': sliced
                  .map((r) => {
                        'poscode': r.poscode,
                        'beginTime': r.beginTime,
                        'duration': r.duration,
                        'amount': r.amount,
                      })
                  .toList(),
            });
          } catch (e) {
            return McpToolResult.error('查询热水使用记录失败: $e');
          }
        }

        if (action != 'start' && action != 'stop') {
          return McpToolResult.error('不支持的操作类型: $action');
        }

        var poscode = (arguments['poscode'] as String?)?.trim() ?? '';
        if (poscode.isEmpty) {
          poscode = (await service.loadSavedPoscode()) ?? '';
        }
        if (poscode.isEmpty) {
          return McpToolResult.error(
            '请提供热水设备编号 (poscode)，或先调用 get_devices 查看常用设备。',
          );
        }

        final confirmed = arguments['confirmed'] == true;
        final actionLabel = action == 'start' ? '开启热水阀' : '关闭热水阀';

        if (!confirmed) {
          return McpToolResult.json({
            'success': true,
            'requiresConfirmation': true,
            'action': action,
            'poscode': poscode,
            'message':
                '请向用户确认是否$actionLabel（设备编号：$poscode）。获得明确同意后，请以 confirmed=true 再次调用。',
          });
        }

        try {
          if (action == 'start') {
            final result = await service.start(poscode);
            return McpToolResult.json({
              'success': true,
              'action': 'start',
              'poscode': result.poscode.isNotEmpty ? result.poscode : poscode,
              'posname': result.posname,
              'message': '热水阀已开启',
            });
          } else {
            await service.stop(poscode);
            return McpToolResult.json({
              'success': true,
              'action': 'stop',
              'poscode': poscode,
              'message': '热水阀已关闭',
            });
          }
        } catch (e) {
          return McpToolResult.error('$actionLabel失败: $e');
        }
      },
    );
  }
}
