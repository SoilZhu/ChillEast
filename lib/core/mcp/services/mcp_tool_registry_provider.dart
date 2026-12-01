import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'mcp_tool_registry_core.dart';

/// Pure core MCP Tool Registry provider.
///
/// Application startup overrides this provider via `ProviderScope(overrides: ...)`
/// in `main.dart` using `buildAppMcpToolRegistry` so `lib/core/` has no direct
/// dependency on `lib/features/`.
final mcpToolRegistryProvider = Provider<McpToolRegistry>((ref) {
  return McpToolRegistry();
});
