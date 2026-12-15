import 'package:flutter_test/flutter_test.dart';
import 'package:ChillEast/core/mcp/models/mcp_tool.dart';
import 'package:ChillEast/core/mcp/services/mcp_tool_registry.dart';

void main() {
  group('McpToolRegistry aliases', () {
    test('alias resolves for calls but is hidden from tools/list', () async {
      final registry = McpToolRegistry();
      registry.register(
        McpTool(
          name: 'canonical_tool',
          description: 'canonical',
          inputSchema: const {'type': 'object'},
          handler: (_) async => McpToolResult.text('ok'),
        ),
      );
      registry.registerAlias('legacy_tool', 'canonical_tool');

      expect(registry.getTool('legacy_tool')?.name, 'canonical_tool');
      expect(
        registry.listTools().map((tool) => tool['name']).toList(),
        ['canonical_tool'],
      );

      final result = await registry.callTool('legacy_tool');
      expect(result.isError, isFalse);
    });

    test('canonical name wins over an alias with the same name', () {
      final registry = McpToolRegistry();
      registry.register(
        McpTool(
          name: 'canonical_tool',
          description: 'canonical',
          inputSchema: const {'type': 'object'},
          handler: (_) async => McpToolResult.text('canonical'),
        ),
      );
      registry.registerAlias('canonical_tool', 'other');

      expect(registry.getTool('canonical_tool')?.name, 'canonical_tool');
    });
  });
}
