import 'package:html/parser.dart' as html_parser;

import '../../../core/mcp/models/mcp_tool.dart';
import '../../../features/campus_notice/models/campus_notice_models.dart';
import '../../../features/campus_notice/services/campus_notice_service.dart';

/// MCP Tool: 校园官网公告与学术活动查询 (query_campus_notices)
class CampusNoticeTool {
  static const String toolName = 'query_campus_notices';

  static McpTool create({
    CampusNoticeService? service,
  }) {
    final noticeService = service ?? CampusNoticeService();

    return McpTool(
      name: toolName,
      description:
          '查询学校官网聚合的校园公告（notify）与学术活动讲座（activity）。支持列出公告来源站点、按分组/站点/关键词筛选列表，以及获取指定公告的完整正文以便总结或提取时间地点。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'action': {
            'type': 'string',
            'enum': ['query', 'get_detail', 'list_sources'],
            'description':
                '操作类型：query(查询公告/学术活动列表, 默认), get_detail(获取公告正文全文), list_sources(列出可用来源站点)。',
            'default': 'query',
          },
          'group': {
            'type': 'string',
            'enum': ['notify', 'activity'],
            'description': '分组：notify(全校通知公告, 默认) 或 activity(学术活动/讲座)。',
            'default': 'notify',
          },
          'slug': {
            'type': 'string',
            'description': '可选的来源站点标识（可先通过 list_sources 获取）。',
          },
          'keyword': {
            'type': 'string',
            'description': '按公告标题或来源站点名称进行关键词过滤（仅 query 时有效）。',
          },
          'page': {
            'type': 'integer',
            'description': '页码，从 1 开始，默认 1。',
            'default': 1,
          },
          'limit': {
            'type': 'integer',
            'description': '每页条数，默认 20，最大 50。',
            'default': 20,
          },
          'fullUrl': {
            'type': 'string',
            'description':
                '当 action=get_detail 时必填，传入 query 返回条目中的 fullUrl。',
          },
        },
      },
      handler: (arguments) async {
        final action = (arguments['action'] as String?)?.trim() ?? 'query';

        if (action == 'list_sources') {
          try {
            final sources = await noticeService.fetchSources();
            return McpToolResult.json({
              'success': true,
              'count': sources.length,
              'sources': sources
                  .map((s) => {
                        'slug': s.slug,
                        'name': s.name,
                        'group': s.group.pathSegment,
                        'groupLabel': s.group.label,
                        'url': s.url,
                      })
                  .toList(),
            });
          } catch (e) {
            return McpToolResult.error('获取校园公告来源站点失败: $e');
          }
        }

        if (action == 'get_detail') {
          final fullUrl = (arguments['fullUrl'] as String?)?.trim() ?? '';
          if (fullUrl.isEmpty) {
            return McpToolResult.error('获取公告正文失败：请提供 fullUrl 参数');
          }
          try {
            final htmlBody = await noticeService.fetchFulltextBody(fullUrl);
            final plainText = _htmlToReadableText(htmlBody);
            const maxChars = 6000;
            final truncated = plainText.length > maxChars;
            final content = truncated
                ? '${plainText.substring(0, maxChars)}\n...(正文过长已截断)'
                : plainText;
            return McpToolResult.json({
              'success': true,
              'fullUrl': fullUrl,
              'truncated': truncated,
              'content': content,
            });
          } catch (e) {
            return McpToolResult.error('获取校园公告正文失败: $e');
          }
        }

        // action == 'query'
        final groupStr = (arguments['group'] as String?)?.trim() ?? 'notify';
        final group = groupStr == 'activity'
            ? CampusNoticeGroup.activity
            : CampusNoticeGroup.notify;
        final slug = (arguments['slug'] as String?)?.trim();
        final keyword = (arguments['keyword'] as String?)?.trim().toLowerCase();
        final page = (arguments['page'] as num?)?.toInt() ?? 1;
        final rawLimit = (arguments['limit'] as num?)?.toInt() ?? 20;
        final limit = rawLimit.clamp(1, 50);

        try {
          final feed = await noticeService.fetchFeed(
            group: group,
            slug: (slug == null || slug.isEmpty) ? null : slug,
            page: page < 1 ? 1 : page,
            limit: limit,
          );

          var items = feed.items;
          if (keyword != null && keyword.isNotEmpty) {
            items = items
                .where((item) =>
                    item.title.toLowerCase().contains(keyword) ||
                    item.siteName.toLowerCase().contains(keyword))
                .toList();
          }

          return McpToolResult.json({
            'success': true,
            'group': feed.group.pathSegment,
            'groupLabel': feed.group.label,
            'page': feed.page,
            'totalPages': feed.totalPages,
            'total': feed.total,
            'updatedAt': feed.updatedAt,
            'count': items.length,
            'items': items
                .map((item) => {
                      'id': item.id,
                      'title': item.title,
                      'siteName': item.siteName,
                      'site': item.site,
                      'date': item.date,
                      'attachment': item.attachment,
                      'url': item.url,
                      'fullUrl': item.fullUrl,
                    })
                .toList(),
          });
        } catch (e) {
          return McpToolResult.error('查询校园公告列表失败: $e');
        }
      },
    );
  }

  static String _htmlToReadableText(String html) {
    if (html.trim().isEmpty) return '';
    final doc = html_parser.parseFragment(html);
    final raw = doc.text ?? '';
    return raw
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
  }
}
