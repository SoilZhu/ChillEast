import '../../../core/contracts/weather_contracts.dart';
import '../../../core/mcp/models/mcp_tool.dart';

/// MCP Tool: query weather from the server-backed WeatherGateway.
class WeatherTool {
  static const String toolName = 'query_weather';

  static McpTool create({required WeatherGateway gateway}) {
    return McpTool(
      name: toolName,
      description:
          '查询官方天气数据（中国天气网/CMA）。支持按行政区划代码或省/市/区名称查询，返回当前天气、未来多日预报、气象预警和更新时间。天气是公开数据，不需要登录校园账号；默认查询长沙市芙蓉区。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'adcode': {
            'type': 'string',
            'description': '行政区划代码，例如岳麓区 430104、芙蓉区 430102。优先使用 adcode。',
          },
          'city': {
            'type': 'string',
            'description': '城市名称，例如“长沙”。未传 adcode 时使用。',
          },
          'district': {
            'type': 'string',
            'description': '区县名称，例如“岳麓区”。未传 adcode 时使用。',
          },
          'days': {
            'type': 'integer',
            'description': '预报天数，1-7，默认 3。',
            'minimum': 1,
            'maximum': 7,
          },
        },
      },
      handler: (arguments) async {
        final adcode = arguments['adcode'] as String?;
        final city = arguments['city'] as String?;
        final district = arguments['district'] as String?;
        final rawDays = arguments['days'];
        final days = rawDays is num ? rawDays.toInt().clamp(1, 7) : 3;
        try {
          final snapshot = await gateway.fetchWeather(
            adcode: adcode,
            city: city,
            district: district,
            days: days,
          );
          return McpToolResult.json(snapshot.toJson());
        } catch (error) {
          return McpToolResult.error('天气查询失败: $error');
        }
      },
    );
  }
}
