import '../../../features/workspace/models/classroom_model.dart';
import '../../../features/workspace/services/classroom_service.dart';
import '../../../core/mcp/models/mcp_tool.dart';

/// MCP Tool: 空教室查询 (query_empty_classrooms)
class ClassroomTool {
  static const String toolName = 'query_empty_classrooms';

  static McpTool create({
    ClassroomService? service,
  }) {
    final classroomService = service ?? ClassroomService();

    return McpTool(
      name: toolName,
      description:
          '查询湖南农业大学各教学楼的空闲教室情况。可按日期（YYYY-MM-DD）、教学楼名称或ID（如“十一教”、“十教”等）、节次（如“0102”、“0304”）和教室类型进行查询；也可获取当前支持的校区、教学楼、节次与教室类型选项列表。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'action': {
            'type': 'string',
            'enum': ['query', 'get_options'],
            'description':
                '操作类型：query(执行空教室查询，默认), get_options(获取可用的校区、教学楼、节次、教室类型与日期范围)。',
            'default': 'query',
          },
          'date': {
            'type': 'string',
            'description': '查询日期，格式 YYYY-MM-DD（如 "2026-12-07"）。默认当天。',
          },
          'building': {
            'type': 'string',
            'description': '教学楼名称或ID（如“十一教”、“第十教学楼”或“01”）。为空则查询全部教学楼。',
          },
          'section': {
            'type': 'string',
            'description':
                '节次代码，例如“0102”(第1-2节)、“0304”(第3-4节)、“0506”(第5-6节)、“0708”(第7-8节)、“0910”(第9-10节)。默认“0102”。',
          },
          'roomType': {
            'type': 'string',
            'description': '教室类型名称或代码（可选，如“一般教室”、“多媒体教室”或“01”）。',
          },
        },
      },
      handler: (arguments) async {
        final action = arguments['action'] as String? ?? 'query';

        // 1. 获取选项列表
        if (action == 'get_options') {
          try {
            final options = await classroomService.fetchOptions();
            return McpToolResult.json({
              'campuses': options.campuses
                  .map((c) => {'campusId': c.campusId, 'campusName': c.campusName})
                  .toList(),
              'buildings': options.buildings
                  .map((b) => {'buildingId': b.buildingId, 'buildingName': b.buildingName})
                  .toList(),
              'nodes': options.nodes
                  .map((n) => {'nodeId': n.nodeId, 'nodeName': n.nodeName})
                  .toList(),
              'roomTypes': options.roomTypes
                  .map((t) => {'code': t.code, 'name': t.name})
                  .toList(),
              if (options.dateRange != null)
                'dateRange': {
                  'startDate': _formatDate(options.dateRange!.startDate),
                  'endDate': _formatDate(options.dateRange!.endDate),
                },
            });
          } catch (e) {
            return McpToolResult.error('获取空教室查询选项失败: $e');
          }
        }

        // 2. 执行查询
        final date = _resolveDate(arguments['date']?.toString());
        final sectionRaw =
            (arguments['section'] ?? arguments['nodeId'] ?? '').toString().trim();
        final nodeId = sectionRaw.isEmpty ? '0102' : sectionRaw;
        final buildingQuery = (arguments['building'] ?? '').toString().trim();
        final roomTypeQuery = (arguments['roomType'] ?? '').toString().trim();

        var buildingId = '';
        var buildingLabel = buildingQuery;
        var roomTypeCode = '';

        if (buildingQuery.isNotEmpty || roomTypeQuery.isNotEmpty) {
          try {
            final options = await classroomService.fetchOptions();
            if (buildingQuery.isNotEmpty) {
              final matchedBuilding =
                  _matchBuilding(options.buildings, buildingQuery);
              if (matchedBuilding != null) {
                buildingId = matchedBuilding.buildingId;
                buildingLabel = matchedBuilding.buildingName;
              } else {
                buildingId = buildingQuery;
              }
            }
            if (roomTypeQuery.isNotEmpty) {
              final matchedType =
                  _matchRoomType(options.roomTypes, roomTypeQuery);
              roomTypeCode = matchedType?.code ?? roomTypeQuery;
            }
          } catch (_) {
            buildingId = buildingQuery;
            roomTypeCode = roomTypeQuery;
          }
        }

        try {
          final classrooms = await classroomService.queryClassrooms(
            date: date,
            nodeId: nodeId,
            buildingId: buildingId,
            roomTypeCode: roomTypeCode,
          );

          final results = classrooms.map((c) {
            return {
              'classroomName': c.jsmc,
              'seats': c.zws,
              if (c.buildingName.isNotEmpty) 'building': c.buildingName,
              if (c.campusName.isNotEmpty) 'campus': c.campusName,
              if (c.idleTime.isNotEmpty) 'idleTime': c.idleTime,
            };
          }).toList();

          return McpToolResult.json({
            'date': date,
            'nodeId': nodeId,
            'buildingId': buildingId,
            if (buildingLabel.isNotEmpty) 'building': buildingLabel,
            if (roomTypeCode.isNotEmpty) 'roomTypeCode': roomTypeCode,
            'totalCount': results.length,
            'emptyClassrooms': results,
          });
        } catch (e) {
          return McpToolResult.error('查询空教室失败: $e');
        }
      },
    );
  }

  static String _resolveDate(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) {
      return trimmed;
    }
    return _formatDate(DateTime.now());
  }

  static String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static ClassroomBuilding? _matchBuilding(
    List<ClassroomBuilding> buildings,
    String query,
  ) {
    final q = query.trim().toLowerCase();
    for (final b in buildings) {
      if (b.buildingId.toLowerCase() == q ||
          b.buildingName.toLowerCase() == q) {
        return b;
      }
    }
    final normalized = q.replaceAll('第', '').replaceAll('教学楼', '教');
    for (final b in buildings) {
      final name = b.buildingName.toLowerCase();
      if (name.contains(q) || name.contains(normalized)) {
        return b;
      }
    }
    return null;
  }

  static ClassroomTypeOption? _matchRoomType(
    List<ClassroomTypeOption> types,
    String query,
  ) {
    final q = query.trim().toLowerCase();
    for (final t in types) {
      if (t.code.toLowerCase() == q || t.name.toLowerCase() == q) {
        return t;
      }
    }
    for (final t in types) {
      if (t.name.toLowerCase().contains(q)) {
        return t;
      }
    }
    return null;
  }
}
