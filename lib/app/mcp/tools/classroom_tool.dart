import 'package:chilleast_core/chilleast_core.dart';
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
              if (c.classroomId.isNotEmpty) 'classroomId': c.classroomId,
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

/// MCP Tool: 借教室规则、审核人与申请记录查询 (query_classroom_borrow_info)
class ClassroomBorrowInfoTool {
  static const String toolName = 'query_classroom_borrow_info';

  static McpTool create({
    ClassroomService? service,
  }) {
    final classroomService = service ?? ClassroomService();

    return McpTool(
      name: toolName,
      description:
          '查询借教室相关配置规则（config）、指定教室的可选审核人列表（reviewers），或当前用户的借教室申请记录（records）。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'action': {
            'type': 'string',
            'enum': ['records', 'config', 'reviewers'],
            'description':
                '操作类型：records(查询我的借教室记录, 默认), config(查询借教室须知与字段要求), reviewers(查询指定教室可选审核人)。',
            'default': 'records',
          },
          'classroomId': {
            'type': 'string',
            'description':
                '教室 ID（action=reviewers 时必填，可从 query_empty_classrooms 返回的 classroomId 获取）。',
          },
        },
      },
      handler: (arguments) async {
        final action = (arguments['action'] as String?)?.trim() ?? 'records';

        if (action == 'config') {
          try {
            final config = await classroomService.fetchBorrowConfig();
            return McpToolResult.json({
              'success': true,
              'tips': config.tips,
              'minReasonLength': config.minReasonLength,
              'phoneRequired': config.phoneRequired,
              'skipReviewer': config.skipReviewer,
            });
          } catch (e) {
            return McpToolResult.error('获取借教室规则失败: $e');
          }
        }

        if (action == 'reviewers') {
          final classroomId =
              (arguments['classroomId'] as String?)?.trim() ?? '';
          if (classroomId.isEmpty) {
            return McpToolResult.error('查询审核人失败：请提供 classroomId');
          }
          try {
            final reviewers = await classroomService.fetchBorrowReviewers(
              classroomId: classroomId,
            );
            return McpToolResult.json({
              'success': true,
              'classroomId': classroomId,
              'count': reviewers.length,
              'reviewers': reviewers
                  .map((r) => {
                        'userId': r.userId,
                        'name': r.userRealName,
                      })
                  .toList(),
            });
          } catch (e) {
            return McpToolResult.error('获取借教室审核人失败: $e');
          }
        }

        try {
          final records = await classroomService.fetchBorrowRecords();
          return McpToolResult.json({
            'success': true,
            'count': records.length,
            'records': records
                .map((r) => {
                      'classroomName': r.classroomName,
                      'courseName': r.courseName,
                      'campus': r.campus,
                      'building': r.building,
                      'weekly': r.weekly,
                      'dayOfWeek': r.dayOfWeek,
                      'node': r.node,
                      'capacity': r.classroomCapacity,
                      'state': r.state,
                      'phone': r.phone,
                      'remarks': r.remarks,
                      'canRevoke': r.canRevoke,
                      if (r.ywInstanceId.isNotEmpty) 'shid': r.ywInstanceId,
                      if (r.jsjyId.isNotEmpty) 'jyid': r.jsjyId,
                    })
                .toList(),
          });
        } catch (e) {
          return McpToolResult.error('查询借教室记录失败: $e');
        }
      },
    );
  }
}

/// MCP Tool: 提交借教室申请 (submit_classroom_borrow)
class ClassroomBorrowSubmitTool {
  static const String toolName = 'submit_classroom_borrow';

  static McpTool create({
    ClassroomService? service,
  }) {
    final classroomService = service ?? ClassroomService();

    return McpTool(
      name: toolName,
      description:
          '提交借教室申请。需先通过 query_empty_classrooms 获取目标教室的 classroomId，并通过 query_classroom_borrow_info(action=config) 了解字数与电话要求。'
          '暂不支持代传附件（如需附件请提醒用户在 App 内提交）。'
          '【重要·确认原则】：首次调用必须保持 confirmed=false 返回申请预览向用户确认，征得明确同意后再传 confirmed=true 正式提交。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'classroomId': {
            'type': 'string',
            'description': '目标教室 ID（必填）。',
          },
          'classroomName': {
            'type': 'string',
            'description': '目标教室名称（可选，用于预览展示）。',
          },
          'borrowDate': {
            'type': 'string',
            'description': '借用日期，格式 YYYY-MM-DD（必填）。',
          },
          'section': {
            'type': 'string',
            'description': '节次代码，例如“0102”、“0304”（必填）。',
          },
          'applyReason': {
            'type': 'string',
            'description': '借用事由（必填）。',
          },
          'phone': {
            'type': 'string',
            'description': '联系电话（根据 config.phoneRequired 决定是否必填）。',
          },
          'userIds': {
            'type': 'string',
            'description':
                '审核人 userId，多个用英文逗号分隔；不传则自动使用全部可选审核人。',
          },
          'confirmed': {
            'type': 'boolean',
            'description':
                '是否已获得用户明确确认。首次调用请保持 false，确认后再传 true。',
            'default': false,
          },
        },
        'required': ['classroomId', 'borrowDate', 'section', 'applyReason'],
      },
      handler: (arguments) async {
        final classroomId =
            (arguments['classroomId'] as String?)?.trim() ?? '';
        final classroomName =
            (arguments['classroomName'] as String?)?.trim() ?? '';
        final borrowDate =
            (arguments['borrowDate'] as String?)?.trim() ?? '';
        final sectionRaw = (arguments['section'] ?? arguments['nodeNumber'] ?? '')
            .toString()
            .trim();
        final applyReason =
            (arguments['applyReason'] as String?)?.trim() ?? '';
        final phone = (arguments['phone'] as String?)?.trim() ?? '';
        var userIds = (arguments['userIds'] as String?)?.trim() ?? '';
        final confirmed = arguments['confirmed'] == true;

        if (classroomId.isEmpty) {
          return McpToolResult.error('请提供 classroomId');
        }
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(borrowDate)) {
          return McpToolResult.error('借用日期格式需为 YYYY-MM-DD');
        }
        final nodeNumber = _formatNodeNumber(sectionRaw);
        if (nodeNumber.isEmpty) {
          return McpToolResult.error('请提供有效的节次代码（如 0102）');
        }

        try {
          final config = await classroomService.fetchBorrowConfig();
          if (config.minReasonLength > 0 &&
              applyReason.length < config.minReasonLength) {
            return McpToolResult.error(
              '借用事由至少需要 ${config.minReasonLength} 个字（当前 ${applyReason.length} 字）',
            );
          }
          if (applyReason.isEmpty) {
            return McpToolResult.error('请提供借用事由');
          }
          if (config.phoneRequired && phone.isEmpty) {
            return McpToolResult.error('当前借教室规则要求必须填写联系电话');
          }

          var reviewerNames = <String>[];
          if (!config.skipReviewer) {
            final reviewers = await classroomService.fetchBorrowReviewers(
              classroomId: classroomId,
            );
            if (userIds.isEmpty && reviewers.isNotEmpty) {
              userIds = reviewers.map((r) => r.userId).join(',');
              reviewerNames = reviewers.map((r) => r.userRealName).toList();
            } else if (userIds.isNotEmpty) {
              final selected = userIds.split(',').map((e) => e.trim()).toSet();
              reviewerNames = reviewers
                  .where((r) => selected.contains(r.userId))
                  .map((r) => r.userRealName)
                  .toList();
            }
          } else {
            userIds = '';
          }

          if (!confirmed) {
            return McpToolResult.json({
              'success': true,
              'requiresConfirmation': true,
              'preview': {
                'classroomId': classroomId,
                if (classroomName.isNotEmpty) 'classroomName': classroomName,
                'borrowDate': borrowDate,
                'nodeNumber': nodeNumber,
                'applyReason': applyReason,
                if (phone.isNotEmpty) 'phone': phone,
                if (reviewerNames.isNotEmpty) 'reviewers': reviewerNames,
              },
              'message':
                  '请向用户核对以上借教室申请信息，征得明确同意后以 confirmed=true 再次调用。',
            });
          }

          await classroomService.submitBorrowApplication(
            ClassroomBorrowRequest(
              classroomId: classroomId,
              borrowDate: borrowDate,
              nodeNumber: nodeNumber,
              applyReason: applyReason,
              phone: phone,
              userIds: userIds,
            ),
          );

          return McpToolResult.json({
            'success': true,
            'classroomId': classroomId,
            'borrowDate': borrowDate,
            'nodeNumber': nodeNumber,
            'message': '借教室申请已提交',
          });
        } catch (e) {
          return McpToolResult.error('提交借教室申请失败: $e');
        }
      },
    );
  }

  static String _formatNodeNumber(String rawNodeId) {
    final cleaned = rawNodeId.replaceAll('-', '').replaceAll(',', '').trim();
    if (cleaned.length == 2) {
      return '$cleaned$cleaned';
    }
    return cleaned;
  }
}

/// MCP Tool: 撤销借教室申请 (revoke_classroom_borrow)
class ClassroomBorrowRevokeTool {
  static const String toolName = 'revoke_classroom_borrow';

  static McpTool create({
    ClassroomService? service,
  }) {
    final classroomService = service ?? ClassroomService();

    return McpTool(
      name: toolName,
      description:
          '撤销待审核的借教室申请。shid 和 jyid 可通过 query_classroom_borrow_info(action=records) 获取。'
          '【重要·确认原则】：首次调用必须保持 confirmed=false，向用户确认后再传 confirmed=true 执行撤销。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'shid': {
            'type': 'string',
            'description': '记录中的 shid (ywInstanceId)。',
          },
          'jyid': {
            'type': 'string',
            'description': '记录中的 jyid (jsjyId)。',
          },
          'confirmed': {
            'type': 'boolean',
            'description': '是否已获得用户明确确认。',
            'default': false,
          },
        },
        'required': ['shid', 'jyid'],
      },
      handler: (arguments) async {
        final shid = (arguments['shid'] as String?)?.trim() ?? '';
        final jyid = (arguments['jyid'] as String?)?.trim() ?? '';
        final confirmed = arguments['confirmed'] == true;

        if (shid.isEmpty || jyid.isEmpty) {
          return McpToolResult.error('撤销借教室申请失败：请提供 shid 和 jyid');
        }

        if (!confirmed) {
          return McpToolResult.json({
            'success': true,
            'requiresConfirmation': true,
            'shid': shid,
            'jyid': jyid,
            'message':
                '撤销借教室申请后不可恢复，请向用户确认后以 confirmed=true 再次调用。',
          });
        }

        try {
          await classroomService.revokeBorrowApplication(
            shid: shid,
            jyid: jyid,
          );
          return McpToolResult.json({
            'success': true,
            'shid': shid,
            'jyid': jyid,
            'message': '借教室申请已撤销',
          });
        } catch (e) {
          return McpToolResult.error('撤销借教室申请失败: $e');
        }
      },
    );
  }
}
