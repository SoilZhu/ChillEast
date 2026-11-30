import '../models/mcp_protocol.dart';
import '../models/mcp_tool.dart';

class McpToolRegistry {
  final Map<String, McpTool> _tools = {};

  McpToolRegistry([List<McpTool>? initialTools]) {
    if (initialTools != null) {
      for (final tool in initialTools) {
        register(tool);
      }
    }
  }

  /// Register an MCP tool
  void register(McpTool tool) {
    _tools[tool.name] = tool;
  }

  /// Unregister a tool by name
  void unregister(String name) {
    _tools.remove(name);
  }

  /// Get a registered tool by name
  McpTool? getTool(String name) => _tools[name];

  /// Get all registered tools
  List<McpTool> getAllTools() => _tools.values.toList();

  /// List all tool definitions conforming to the MCP specification (`tools/list`)
  List<Map<String, dynamic>> listTools() {
    return _tools.values.map((tool) => tool.toJson()).toList();
  }

  /// Call a registered tool by name with arguments (`tools/call`)
  Future<McpToolResult> callTool(String name,
      [Map<String, dynamic>? arguments]) async {
    final tool = _tools[name];
    if (tool == null) {
      return McpToolResult.error('未知 MCP 工具: $name');
    }
    return await tool.execute(arguments ?? {});
  }

  /// Handle an incoming MCP JSON-RPC 2.0 request
  Future<McpResponse> handleRequest(McpRequest request) async {
    switch (request.method) {
      case 'initialize':
        return McpResponse.success(
          id: request.id,
          result: {
            'protocolVersion': '2024-11-05',
            'serverInfo': {
              'name': 'ChillEast-MCP-Server',
              'version': '1.0.0',
            },
            'capabilities': {
              'tools': {
                'listChanged': false,
              },
            },
          },
        );

      case 'ping':
        return McpResponse.success(id: request.id, result: {});

      case 'tools/list':
        return McpResponse.success(
          id: request.id,
          result: {
            'tools': listTools(),
          },
        );

      case 'tools/call':
        final params = request.params;
        if (params == null) {
          return McpResponse.error(
            id: request.id,
            code: McpError.invalidParams,
            message: '缺少请求参数 params',
          );
        }

        final toolName = params['name'] as String?;
        if (toolName == null || toolName.isEmpty) {
          return McpResponse.error(
            id: request.id,
            code: McpError.invalidParams,
            message: '缺少工具名称 params.name',
          );
        }

        final rawArgs = params['arguments'];
        final Map<String, dynamic> arguments = rawArgs is Map
            ? Map<String, dynamic>.from(rawArgs)
            : <String, dynamic>{};
        final result = await callTool(toolName, arguments);

        return McpResponse.success(
          id: request.id,
          result: result.toJson(),
        );

      default:
        return McpResponse.error(
          id: request.id,
          code: McpError.methodNotFound,
          message: '未知的 MCP 方法: ${request.method}',
        );
    }
  }
}
