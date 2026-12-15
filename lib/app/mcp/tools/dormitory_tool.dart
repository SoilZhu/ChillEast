import '../../../core/mcp/models/mcp_tool.dart';
import '../../../features/dormitory/services/dormitory_service.dart';

/// MCP Tool: 宿舍信息查询 (query_dormitory_info)
class DormitoryTool {
  static const String toolName = 'query_dormitory_info';

  static McpTool create({
    DormitoryService? service,
  }) {
    final dormitoryService = service ?? DormitoryService();

    return McpTool(
      name: toolName,
      description:
          '查询当前用户的宿舍分配信息（楼栋、楼层、房间号、床位号）。在用户报修、查电费或询问寝室位置时可自动调用此工具补全宿舍上下文。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'forceRefresh': {
            'type': 'boolean',
            'description': '是否强制从学工系统刷新（默认 false，优先使用本地缓存）。',
            'default': false,
          },
        },
      },
      handler: (arguments) async {
        final forceRefresh = arguments['forceRefresh'] == true;
        try {
          final info = forceRefresh
              ? await dormitoryService.fetchDormitoryInfo(forceRefresh: true)
              : (await dormitoryService.getCachedDormitoryInfo() ??
                  await dormitoryService.fetchDormitoryInfo());

          return McpToolResult.json({
            'success': true,
            'isAssigned': info.isAssigned,
            'building': info.building,
            'floor': info.floor,
            'room': info.room,
            'bed': info.bed,
          });
        } catch (e) {
          return McpToolResult.error('查询宿舍信息失败: $e');
        }
      },
    );
  }
}
