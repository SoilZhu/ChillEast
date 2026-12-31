import 'dart:convert';

import 'package:ChillEast/app/mcp/tools/personal_info_tool.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sampleProfile = StudentProfile(
    studentId: '2023000001',
    name: '测试学生',
    gender: '男',
    dateBirth: '2005-01-01',
    className: '软件工程2301',
    majorName: '软件工程',
    academy: '信息与智能科学技术学院',
    trainingLevel: '本科',
    inGrade: '2023',
  );

  test('returns cached profile without calling fetchRemote', () async {
    var remoteCalled = false;
    final tool = PersonalInfoTool.create(
      readCached: () async => sampleProfile,
      fetchRemote: () async {
        remoteCalled = true;
        return sampleProfile;
      },
      writeCached: (_) async {},
    );

    final res = await tool.handler({});
    expect(res.isError, isFalse);
    expect(remoteCalled, isFalse);
    final json = jsonDecode(res.content.first.text!) as Map<String, dynamic>;
    expect(json['studentId'], '2023000001');
    expect(json['majorName'], '软件工程');
    expect(json['className'], '软件工程2301');
  });

  test('fetches remote and caches when forceRefresh is true', () async {
    StudentProfile? written;
    final tool = PersonalInfoTool.create(
      readCached: () async => sampleProfile,
      fetchRemote: () async => sampleProfile,
      writeCached: (p) async => written = p,
    );

    final res = await tool.handler({'forceRefresh': true});
    expect(res.isError, isFalse);
    expect(written, isNotNull);
    expect(written!.name, '测试学生');
  });
}
