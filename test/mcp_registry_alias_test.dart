import 'package:ChillEast/core/mcp/models/mcp_tool.dart';
import 'package:ChillEast/core/mcp/services/mcp_tool_registry.dart';
import 'package:flutter_test/flutter_test.dart';

McpTool _fake(String name) {
  return McpTool(
    name: name,
    description: 'fake tool $name',
    inputSchema: const {'type': 'object', 'properties': <String, dynamic>{}},
    handler: (arguments) async => McpToolResult.text('ok:$name'),
  );
}

void main() {
  group('McpToolRegistry aliases', () {
    test('别名不出现在工具列表里', () {
      final registry = McpToolRegistry([_fake('canonical')]);
      registry.registerAlias('alias', 'canonical');

      expect(registry.getAllTools().map((t) => t.name).toList(), ['canonical']);
      expect(registry.listTools().length, 1);
      expect(
        registry.listTools().first['name'],
        'canonical',
      );
    });

    test('别名仍然可以被调用', () async {
      final registry = McpToolRegistry([_fake('canonical')]);
      registry.registerAlias('alias', 'canonical');

      final result = await registry.callTool('alias');
      expect(result.isError, false);
      expect(result.content.first.text, 'ok:canonical');
    });

    test('未知工具返回错误', () async {
      final registry = McpToolRegistry();
      final result = await registry.callTool('missing_tool');
      expect(result.isError, true);
    });

    test('删除规范工具时一并清理指向它的别名', () async {
      final registry = McpToolRegistry([_fake('canonical')]);
      registry.registerAlias('alias', 'canonical');
      registry.unregister('canonical');

      expect(registry.getAllTools(), isEmpty);
      expect((await registry.callTool('alias')).isError, true);
    });
  });
}
