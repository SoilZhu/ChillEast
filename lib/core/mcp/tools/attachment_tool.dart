import '../../ai/models/ai_attachment.dart';
import '../../ai/services/ai_attachment_store.dart';
import '../models/mcp_tool.dart';

/// MCP Tool: 列出当前会话已解析的文档附件 (list_attachments)
class AttachmentListTool {
  static const String toolName = 'list_attachments';

  static McpTool create({required AiAttachmentStore store}) {
    return McpTool(
      name: toolName,
      description: '列出当前对话中已加载的 docx / xlsx 文档附件及其结构元信息（字数、段落数、Sheet 名称和行列数）。',
      inputSchema: {
        'type': 'object',
        'properties': <String, dynamic>{},
      },
      handler: (arguments) async {
        final docs = store.getAll();
        return McpToolResult.json({
          'success': true,
          'count': docs.length,
          'attachments': docs.map((d) => d.toMetadataJson()).toList(),
        });
      },
    );
  }
}

/// MCP Tool: 按需分段读取 docx 或分页读取 xlsx 工作表 (read_attachment_content)
class AttachmentReadTool {
  static const String toolName = 'read_attachment_content';

  static McpTool create({required AiAttachmentStore store}) {
    return McpTool(
      name: toolName,
      description:
          '按需读取已上传的 docx / xlsx 文档内容。docx 按字符 offset/limit 分段读取；xlsx 按 sheet（名称或索引）+ start_row/row_count 分页读取为 Markdown 表格。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'attachment_id': {
            'type': 'string',
            'description': '附件 ID（来自用户消息摘要或 list_attachments 返回值）。',
          },
          'offset': {
            'type': 'integer',
            'description': 'docx 起始字符偏移量（默认 0）。',
            'default': 0,
          },
          'limit': {
            'type': 'integer',
            'description': 'docx 单次读取字符数（默认 4000，最大 8000）。',
            'default': 4000,
          },
          'sheet': {
            'type': 'string',
            'description': 'xlsx 工作表名称或从 0 开始的索引（可选，默认首个工作表）。',
          },
          'start_row': {
            'type': 'integer',
            'description': 'xlsx 起始行号（从 0 开始，默认 0）。',
            'default': 0,
          },
          'row_count': {
            'type': 'integer',
            'description': 'xlsx 单次读取行数（默认 50，最大 150）。',
            'default': 50,
          },
        },
        'required': ['attachment_id'],
      },
      handler: (arguments) async {
        final id = (arguments['attachment_id'] ?? '').toString().trim();
        final doc = store.get(id);
        if (doc == null) {
          return McpToolResult.error(
            '未找到附件 "$id"，请先调用 list_attachments 查看可用附件 ID。',
          );
        }

        if (doc.kind == AiAttachmentKind.docx) {
          final offset = _asInt(arguments['offset'], 0).clamp(0, doc.fullText.length);
          final limit = _asInt(arguments['limit'], 4000).clamp(100, 8000);
          final end = (offset + limit).clamp(offset, doc.fullText.length);
          return McpToolResult.json({
            'success': true,
            'attachment_id': doc.attachmentId,
            'name': doc.name,
            'type': 'docx',
            'offset': offset,
            'end': end,
            'total_chars': doc.fullText.length,
            'has_more': end < doc.fullText.length,
            'content': doc.fullText.substring(offset, end),
          });
        }

        if (doc.kind == AiAttachmentKind.xlsx) {
          if (doc.sheets.isEmpty) {
            return McpToolResult.json({
              'success': true,
              'attachment_id': doc.attachmentId,
              'name': doc.name,
              'type': 'xlsx',
              'content': '（工作簿为空）',
            });
          }
          final sheet = _resolveSheet(doc.sheets, arguments['sheet']);
          if (sheet == null) {
            return McpToolResult.error(
              '未找到工作表 "${arguments['sheet']}"，可用工作表：${doc.sheets.map((s) => s.name).join('、')}',
            );
          }
          final startRow = _asInt(arguments['start_row'], 0).clamp(0, sheet.rowCount);
          final rowCount = _asInt(arguments['row_count'], 50).clamp(1, 150);
          final endRow = (startRow + rowCount).clamp(startRow, sheet.rowCount);
          return McpToolResult.json({
            'success': true,
            'attachment_id': doc.attachmentId,
            'name': doc.name,
            'type': 'xlsx',
            'sheet': sheet.name,
            'start_row': startRow,
            'end_row': endRow,
            'total_rows': sheet.rowCount,
            'total_columns': sheet.columnCount,
            'has_more': endRow < sheet.rowCount,
            'content': sheet.toMarkdownSlice(
              startRow: startRow,
              maxRows: rowCount,
              maxColumns: 25,
            ),
          });
        }

        return McpToolResult.error('不支持的附件类型：${doc.kind.name}');
      },
    );
  }
}

/// MCP Tool: 在已上传的 docx / xlsx 附件中检索关键词 (search_attachment)
class AttachmentSearchTool {
  static const String toolName = 'search_attachment';

  static McpTool create({required AiAttachmentStore store}) {
    return McpTool(
      name: toolName,
      description: '在当前会话已上传的 docx / xlsx 文档中检索关键词，返回命中的段落或 Excel 行（带工作表名与行号）。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'query': {
            'type': 'string',
            'description': '要检索的关键词（不区分大小写）。',
          },
          'attachment_id': {
            'type': 'string',
            'description': '可选，仅检索指定附件 ID；不传则检索全部文档附件。',
          },
          'max_results': {
            'type': 'integer',
            'description': '最多返回的命中条数（默认 20，最大 50）。',
            'default': 20,
          },
        },
        'required': ['query'],
      },
      handler: (arguments) async {
        final query = (arguments['query'] ?? '').toString().trim();
        if (query.isEmpty) {
          return McpToolResult.error('检索关键词 query 不能为空');
        }
        final targetId = (arguments['attachment_id'] ?? '').toString().trim();
        final maxResults = _asInt(arguments['max_results'], 20).clamp(1, 50);

        final docs = targetId.isNotEmpty
            ? [if (store.get(targetId) != null) store.get(targetId)!]
            : store.getAll();

        if (docs.isEmpty) {
          return McpToolResult.json({
            'success': true,
            'query': query,
            'match_count': 0,
            'matches': const <dynamic>[],
          });
        }

        final lowerQuery = query.toLowerCase();
        final matches = <Map<String, dynamic>>[];

        for (final doc in docs) {
          if (matches.length >= maxResults) break;

          if (doc.kind == AiAttachmentKind.docx) {
            final paragraphs = doc.fullText.split('\n\n');
            for (var i = 0; i < paragraphs.length; i++) {
              if (matches.length >= maxResults) break;
              final para = paragraphs[i];
              if (para.toLowerCase().contains(lowerQuery)) {
                final snippet = para.length > 300 ? '${para.substring(0, 300)}…' : para;
                matches.add({
                  'attachment_id': doc.attachmentId,
                  'name': doc.name,
                  'type': 'docx',
                  'paragraph_index': i + 1,
                  'snippet': snippet,
                });
              }
            }
          } else if (doc.kind == AiAttachmentKind.xlsx) {
            for (final sheet in doc.sheets) {
              if (matches.length >= maxResults) break;
              for (var r = 0; r < sheet.rows.length; r++) {
                if (matches.length >= maxResults) break;
                final row = sheet.rows[r];
                final joined = row.join(' | ');
                if (joined.toLowerCase().contains(lowerQuery)) {
                  matches.add({
                    'attachment_id': doc.attachmentId,
                    'name': doc.name,
                    'type': 'xlsx',
                    'sheet': sheet.name,
                    'row_number': r + 1,
                    'row': joined.length > 400 ? '${joined.substring(0, 400)}…' : joined,
                  });
                }
              }
            }
          }
        }

        return McpToolResult.json({
          'success': true,
          'query': query,
          'match_count': matches.length,
          'truncated': matches.length >= maxResults,
          'matches': matches,
        });
      },
    );
  }
}

ParsedExcelSheet? _resolveSheet(
  List<ParsedExcelSheet> sheets,
  dynamic rawSheet,
) {
  if (rawSheet == null) return sheets.first;
  final s = rawSheet.toString().trim();
  if (s.isEmpty) return sheets.first;

  for (final sheet in sheets) {
    if (sheet.name == s) return sheet;
  }
  final lower = s.toLowerCase();
  for (final sheet in sheets) {
    if (sheet.name.toLowerCase() == lower) return sheet;
  }
  final idx = int.tryParse(s);
  if (idx != null && idx >= 0 && idx < sheets.length) {
    return sheets[idx];
  }
  return null;
}

int _asInt(dynamic value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}
