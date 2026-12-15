import '../models/mcp_protocol.dart';
import '../models/mcp_tool.dart';

class McpToolRegistry {
  final Map<String, McpTool> _tools = {};

  /// 旧名称/兼容名称 -> 正式工具名。
  ///
  /// 别名仅用于解析 `tools/call`，不会出现在 `tools/list` 中，
  /// 避免模型看到同一能力的多份重复 schema。
  final Map<String, String> _aliases = {};

  McpToolRegistry([List<McpTool>? initialTools]) {
    if (initialTools != null) {
      for (final tool in initialTools) {
        register(tool);
      }
    }
  }

  /// Register an MCP tool
  void register(McpTool tool) {
    // 正式名优先；同名别名不再生效。
    _aliases.remove(tool.name);
    _tools[tool.name] = tool;
  }

  /// Register a compatibility alias without exposing a duplicate schema.
  ///
  /// [alias] is resolved by [getTool]/[callTool], but is omitted from
  /// [listTools]. A canonical tool name always wins over an alias.
  void registerAlias(String alias, String target) {
    final normalizedAlias = alias.trim();
    final normalizedTarget = target.trim();
    if (normalizedAlias.isEmpty ||
        normalizedTarget.isEmpty ||
        normalizedAlias == normalizedTarget ||
        _tools.containsKey(normalizedAlias)) {
      return;
    }
    _aliases[normalizedAlias] = normalizedTarget;
  }

  /// Unregister a tool by name
  void unregister(String name) {
    _tools.remove(name);
    _aliases.remove(name);
    _aliases.removeWhere((_, target) => target == name);
  }

  /// Get a registered tool by name, resolving compatibility aliases.
  McpTool? getTool(String name) {
    final direct = _tools[name];
    if (direct != null) return direct;

    var target = _aliases[name];
    var guard = 0;
    while (target != null && guard++ < 8) {
      final tool = _tools[target];
      if (tool != null) return tool;
      target = _aliases[target];
    }
    return null;
  }

  /// Get all registered tools
  List<McpTool> getAllTools() => _tools.values.toList();

  /// List all tool definitions conforming to the MCP specification (`tools/list`)
  List<Map<String, dynamic>> listTools() {
    return _tools.values.map((tool) => tool.toJson()).toList();
  }

  /// Call a registered tool by name with arguments (`tools/call`)
  Future<McpToolResult> callTool(String name,
      [Map<String, dynamic>? arguments]) async {
    final tool = getTool(name);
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
