import 'package:chilleast_core/chilleast_core.dart';

import '../../../core/mcp/models/mcp_tool.dart';

/// MCP Tool: 个人信息查询 (query_personal_info)
///
/// 读取个人信息页中的 9 个非敏感学籍字段（优先本地缓存）。
class PersonalInfoTool {
  static const String toolName = 'query_personal_info';

  static McpTool create({
    required Future<StudentProfile?> Function() readCached,
    required Future<StudentProfile> Function() fetchRemote,
    required Future<void> Function(StudentProfile profile) writeCached,
  }) {
    return McpTool(
      name: toolName,
      description:
          '查询当前用户的个人信息（学号、姓名、性别、出生日期、班级、专业、学院、培养层次、年级）。当用户询问自身身份/学籍信息，或填写问卷、请假、整理文档/表格需要个人信息时可调用此工具。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'forceRefresh': {
            'type': 'boolean',
            'description': '是否强制从教务系统刷新（默认 false，优先使用本地缓存）。',
            'default': false,
          },
        },
      },
      handler: (arguments) async {
        final forceRefresh = arguments['forceRefresh'] == true;
        try {
          StudentProfile? profile;
          if (!forceRefresh) {
            profile = await readCached();
          }
          if (profile == null) {
            profile = await fetchRemote();
            await writeCached(profile);
          }

          return McpToolResult.json({
            'success': true,
            'studentId': profile.studentId,
            'name': profile.name,
            'gender': profile.gender,
            'dateBirth': profile.dateBirth,
            'className': profile.className,
            'majorName': profile.majorName,
            'academy': profile.academy,
            'trainingLevel': profile.trainingLevel,
            'inGrade': profile.inGrade,
          });
        } catch (e) {
          return McpToolResult.error('查询个人信息失败: $e');
        }
      },
    );
  }
}
